
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'app_theme.dart';
import 'settings_screen.dart';
import 'reports_screen.dart';
import 'chat_screen.dart';
import 'barcode_service.dart';
import 'meal_breakdown_screen.dart';
import 'db_helper.dart';
import 'food_model.dart';
import 'edit_food_screen.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");
  runApp(const CalManApp());
}

class CalManApp extends StatelessWidget {
  const CalManApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CalMan',
      theme: AppTheme.theme,
      home: const DashboardScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // --- NAVIGATION ---
  int _selectedTab = 0;

  // --- DASHBOARD STATE ---
  File? _selectedImage;
  bool _isAnalyzing = false;
  late final String _apiKey = dotenv.env['GEMINI_API_KEY'] ?? '';

  List<Map<String, dynamic>> _todayLogs = [];
  int _totalCalories = 0;
  int _totalProtein = 0;
  int _totalCarbs = 0;
  int _totalFat = 0;

  // Water
  int _waterGlasses = 0;
  int _waterGoal = 8;

  // Goals
  int _dailyGoal = 2200;
  int _protGoal = 150;
  int _carbGoal = 250;
  int _fatGoal = 70;

  final TextEditingController _textInputCtrl = TextEditingController();
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _refreshData();
  }

  // =================== DATA LOADING ===================

  Future<void> _refreshData() async {
    final prefs = await SharedPreferences.getInstance();
    String dateStr = _selectedDate.toIso8601String().split('T')[0];

    final logs = await DatabaseHelper.instance.getLogsByDate(dateStr);

    int cals = 0, prot = 0, carb = 0, fat = 0;
    for (var log in logs) {
      cals += (log['calories'] as int);
      prot += (log['protein'] as int);
      carb += (log['carbs'] as int);
      fat += (log['fat'] as int);
    }

    setState(() {
      _dailyGoal = prefs.getInt('goal_cals') ?? 2200;
      _protGoal = prefs.getInt('goal_prot') ?? 150;
      _carbGoal = prefs.getInt('goal_carb') ?? 250;
      _fatGoal = prefs.getInt('goal_fat') ?? 70;
      _waterGoal = prefs.getInt('goal_water') ?? 8;
      _waterGlasses = prefs.getInt('water_$dateStr') ?? 0;
      _todayLogs = logs;
      _totalCalories = cals;
      _totalProtein = prot;
      _totalCarbs = carb;
      _totalFat = fat;
    });
  }

  Future<void> _saveWater() async {
    final prefs = await SharedPreferences.getInstance();
    String dateStr = _selectedDate.toIso8601String().split('T')[0];
    await prefs.setInt('water_$dateStr', _waterGlasses);
  }

  // =================== DATE PICKER ===================

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
                primary: AppTheme.neonGreen, onPrimary: Colors.black),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _selectedDate) {
      setState(() => _selectedDate = picked);
      _refreshData();
    }
  }

  // =================== IMAGE & AI ===================

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? pickedFile = await ImagePicker().pickImage(source: source);
      if (pickedFile != null) {
        setState(() => _selectedImage = File(pickedFile.path));
        _analyzeFood();
      }
    } catch (e) {
      debugPrint("Error: $e");
    }
  }

  Future<void> _analyzeFood() async {
    String userText = _textInputCtrl.text.trim();
    if (_selectedImage == null && userText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please type a food or take a photo.")));
      return;
    }

    setState(() => _isAnalyzing = true);

    try {
      final model =
          GenerativeModel(model: 'gemini-2.5-flash', apiKey: _apiKey);
      final List<Part> parts = [];

      String finalPrompt = """
        Analyze this food request.
        
        INPUT CONTEXT:
        - User Text Input: "$userText" 
        (If this text is provided, use it to CLARIFY the image identification or OVERRIDE the quantity. If no image is provided, use this text as the sole input.)

        STRICT ANALYSIS RULES:
        1. Identify EVERY distinct food item.
        2. COUNT the exact number of pieces (e.g., 1 roti, 2 rotis).
        3. Estimate calories PER PIECE/SERVING, not total.
        4. If you see multiple items (e.g., Roti + Dal), create separate entries.
        5. For reference: 1 roti/chapati = ~80-120 calories, 1 rice serving = ~200 calories.

        OUTPUT FORMAT:
        Return a JSON ARRAY with ONE entry per food type:
        [{"food_name": "String", "item_count": int, "calories": int, "protein": int, "carbs": int, "fat": int}, ...]

        EXAMPLE: 
        If you see 3 rotis, return: {"food_name": "Roti", "item_count": 3, "calories": 100, ...} 
        (Note: 'calories' MUST be per 1 roti, 'item_count' is 3).
        
        IMPORTANT: Use DOUBLE QUOTES for keys/values. No markdown.
      """;

      parts.add(TextPart(finalPrompt));

      if (_selectedImage != null) {
        final imageBytes = await _selectedImage!.readAsBytes();
        parts.add(DataPart('image/jpeg', imageBytes));
      }

      final response = await model.generateContent([Content.multi(parts)]);

      if (response.text != null) {
        List<FoodNutrition> mealItems = FoodNutrition.parseList(response.text!);

        if (mounted && mealItems.isNotEmpty) {
          _textInputCtrl.clear();

          Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => MealBreakdownScreen(items: mealItems)),
          ).then((_) {
            _refreshData();
            setState(() => _selectedImage = null);
          });
        }
      }
    } catch (e) {
      debugPrint("Error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    } finally {
      setState(() => _isAnalyzing = false);
    }
  }

  // =================== BARCODE SCANNER ===================

  Future<void> _scanBarcode() async {
    final food = await BarcodeService.scanAndFetch(context);
    if (food != null && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => EditFoodScreen(
            foodData: food,
            selectedDate: _selectedDate,
          ),
        ),
      ).then((_) => _refreshData());
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Product not found or scan cancelled")),
      );
    }
  }

  // =================== HISTORY SHEET ===================

  void _showHistorySheet() async {
    final history = await DatabaseHelper.instance.getHistory();
    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SizedBox(
        height: 500,
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: AppTheme.divider,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Text("Recent Meals",
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold)),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: history.length,
                itemBuilder: (ctx, index) {
                  final item = history[index];
                  return ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                          color: AppTheme.neonGreen.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8)),
                      child: const Icon(Icons.fastfood,
                          color: AppTheme.neonGreen, size: 20),
                    ),
                    title: Text(item['foodName'],
                        style: const TextStyle(color: Colors.white)),
                    subtitle: Text("${item['calories']} kcal",
                        style:
                            const TextStyle(color: AppTheme.neonGreen)),
                    trailing: const Icon(Icons.add_circle,
                        color: AppTheme.neonGreen),
                    onTap: () async {
                      await DatabaseHelper.instance.insertFood({
                        'foodName': item['foodName'],
                        'calories': item['calories'],
                        'protein': item['protein'],
                        'carbs': item['carbs'],
                        'fat': item['fat'],
                        'dateString': _selectedDate
                            .toIso8601String()
                            .split('T')[0],
                        'mealType': 'Lunch',
                      });
                      Navigator.pop(ctx);
                      _refreshData();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content:
                                Text("Added ${item['foodName']} to log")));
                      }
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =================== HELPERS ===================

  List<Map<String, dynamic>> _getLogsFor(String type) {
    return _todayLogs.where((log) => log['mealType'] == type).toList();
  }

  // =================== MAIN BUILD ===================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: IndexedStack(
        index: _selectedTab,
        children: [
          _buildDashboardTab(),
          const ReportsScreen(),
          ChatScreen(apiKey: _apiKey),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border:
              Border(top: BorderSide(color: AppTheme.divider, width: 0.5)),
        ),
        child: BottomNavigationBar(
          currentIndex: _selectedTab,
          onTap: (i) => setState(() => _selectedTab = i),
          backgroundColor: AppTheme.surface,
          selectedItemColor: AppTheme.neonGreen,
          unselectedItemColor: AppTheme.textSecondary,
          type: BottomNavigationBarType.fixed,
          elevation: 0,
          items: const [
            BottomNavigationBarItem(
                icon: Icon(Icons.dashboard_rounded), label: 'Dashboard'),
            BottomNavigationBarItem(
                icon: Icon(Icons.bar_chart_rounded), label: 'Reports'),
            BottomNavigationBarItem(
                icon: Icon(Icons.smart_toy_rounded), label: 'AI Coach'),
          ],
        ),
      ),
    );
  }

  // =================== DASHBOARD TAB ===================

  Widget _buildDashboardTab() {
    double progress = _dailyGoal > 0
        ? (_totalCalories / _dailyGoal).clamp(0.0, 1.0)
        : 0.0;

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("CalMan by Narsian",
                style: TextStyle(
                    color: AppTheme.neonGreen,
                    fontSize: 18,
                    fontWeight: FontWeight.bold)),
            Text(
              _selectedDate.toIso8601String().split('T')[0],
              style: const TextStyle(
                  color: AppTheme.textSecondary, fontSize: 12),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon:
                const Icon(Icons.calendar_month, color: AppTheme.neonGreen),
            onPressed: _selectDate,
          ),
          IconButton(
            icon:
                const Icon(Icons.settings, color: AppTheme.textSecondary),
            onPressed: () async {
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()));
              _refreshData();
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
            // ---- DAILY PROGRESS CARD ----
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.card,
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: AppTheme.neonGreen.withOpacity(0.08)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Daily Progress",
                          style:
                              TextStyle(color: AppTheme.textSecondary)),
                      Text("${(progress * 100).toInt()}%",
                          style: const TextStyle(
                              color: AppTheme.neonGreen,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text("$_totalCalories / $_dailyGoal kcal",
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 15),
                  LinearProgressIndicator(
                    value: progress,
                    backgroundColor: AppTheme.neonGreen.withOpacity(0.1),
                    color: AppTheme.neonGreen,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 20),
                  _buildMacroPieChart(),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _macroStat("Protein", _totalProtein, _protGoal,
                          AppTheme.proteinColor),
                      _macroStat("Carbs", _totalCarbs, _carbGoal,
                          AppTheme.carbColor),
                      _macroStat("Fats", _totalFat, _fatGoal,
                          AppTheme.fatColor),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // ---- WATER TRACKER ----
            _buildWaterTracker(),

            const SizedBox(height: 12),

            // ---- INPUT BAR ----
            _buildInputBar(),

            // ---- IMAGE PREVIEW ----
            if (_selectedImage != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.file(_selectedImage!,
                          height: 80, width: 80, fit: BoxFit.cover),
                    ),
                    Positioned(
                      right: 0,
                      child: GestureDetector(
                        onTap: () =>
                            setState(() => _selectedImage = null),
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                              color: Colors.red, shape: BoxShape.circle),
                          child: const Icon(Icons.close,
                              color: Colors.white, size: 14),
                        ),
                      ),
                    )
                  ],
                ),
              ),

            const SizedBox(height: 12),

            // ---- MEAL SECTIONS ----
            if (_todayLogs.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Text("No meals logged yet",
                      style: TextStyle(color: AppTheme.textSecondary)),
                ),
              )
            else ...[
              _buildMealSection("Breakfast", Colors.orange),
              _buildMealSection("Lunch", Colors.yellow),
              _buildMealSection("Dinner", Colors.purple),
              _buildMealSection("Snacks", Colors.pink),
            ],
        ],
      ),
    );
  }

  // =================== WIDGET BUILDERS ===================

  Widget _buildMacroPieChart() {
    int totalMacros = _totalProtein + _totalCarbs + _totalFat;
    if (totalMacros == 0) totalMacros = 1;

    return SizedBox(
      height: 200,
      child: Stack(
        children: [
          PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 60,
              sections: [
                PieChartSectionData(
                  color: AppTheme.proteinColor,
                  value: _totalProtein.toDouble(),
                  title:
                      '${((_totalProtein / totalMacros) * 100).toInt()}%',
                  radius: 20,
                  titleStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white),
                ),
                PieChartSectionData(
                  color: AppTheme.carbColor,
                  value: _totalCarbs.toDouble(),
                  title:
                      '${((_totalCarbs / totalMacros) * 100).toInt()}%',
                  radius: 20,
                  titleStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white),
                ),
                PieChartSectionData(
                  color: AppTheme.fatColor,
                  value: _totalFat.toDouble(),
                  title:
                      '${((_totalFat / totalMacros) * 100).toInt()}%',
                  radius: 20,
                  titleStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white),
                ),
              ],
            ),
          ),
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text("Consumed",
                    style: TextStyle(
                        color: AppTheme.textSecondary, fontSize: 12)),
                Text("$_totalCalories",
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold)),
                const Text("kcal",
                    style: TextStyle(
                        color: AppTheme.textSecondary, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWaterTracker() {
    double waterProgress =
        _waterGoal > 0 ? (_waterGlasses / _waterGoal).clamp(0.0, 1.0) : 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppTheme.waterColor.withOpacity(0.15)),
      ),
      child: Row(
        children: [
          // Circular progress with water drop
          SizedBox(
            width: 50,
            height: 50,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: waterProgress,
                  backgroundColor: AppTheme.waterColor.withOpacity(0.12),
                  color: AppTheme.waterColor,
                  strokeWidth: 4,
                ),
                const Icon(Icons.water_drop,
                    color: AppTheme.waterColor, size: 22),
              ],
            ),
          ),
          const SizedBox(width: 14),
          // Text
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("$_waterGlasses / $_waterGoal glasses",
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold)),
                Text("${_waterGlasses * 250} ml",
                    style: const TextStyle(
                        color: AppTheme.textSecondary, fontSize: 12)),
              ],
            ),
          ),
          // Buttons
          Container(
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(25),
            ),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.remove,
                      color: AppTheme.waterColor, size: 20),
                  constraints:
                      const BoxConstraints(minWidth: 36, minHeight: 36),
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    if (_waterGlasses > 0) {
                      setState(() => _waterGlasses--);
                      _saveWater();
                    }
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.add,
                      color: AppTheme.waterColor, size: 20),
                  constraints:
                      const BoxConstraints(minWidth: 36, minHeight: 36),
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    setState(() => _waterGlasses++);
                    _saveWater();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Row(
        children: [
          // Text Input
          Expanded(
            child: TextField(
              controller: _textInputCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                hintText: "kya khaya bata",
                hintStyle: TextStyle(color: AppTheme.textSecondary),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 15),
              ),
            ),
          ),
          // Barcode Scanner
          IconButton(
            icon: const Icon(Icons.qr_code_scanner,
                color: AppTheme.neonGreen, size: 22),
            tooltip: "Scan Barcode",
            onPressed: _scanBarcode,
          ),
          // History
          IconButton(
            icon: const Icon(Icons.history,
                color: Color(0xFFFFA827), size: 22),
            tooltip: "Quick Add from History",
            onPressed: _showHistorySheet,
          ),
          // Camera
          IconButton(
            icon: Icon(Icons.camera_alt,
                color: _selectedImage != null
                    ? AppTheme.neonGreen
                    : AppTheme.textSecondary,
                size: 22),
            onPressed: _showPickerSheet,
          ),
          // Send
          Container(
            decoration: const BoxDecoration(
              color: AppTheme.neonGreen,
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: _isAnalyzing
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.black))
                  : const Icon(Icons.send, color: Colors.black, size: 20),
              onPressed: _isAnalyzing ? null : _analyzeFood,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMealSection(String title, Color headerColor) {
    final logs = _getLogsFor(title);
    if (logs.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(title,
              style: TextStyle(
                  color: headerColor,
                  fontSize: 18,
                  fontWeight: FontWeight.bold)),
        ),
        ...logs.map((log) {
          return Dismissible(
            key: Key(log['id'].toString()),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 20),
              color: AppTheme.fatColor,
              child: const Icon(Icons.delete, color: Colors.white),
            ),
            onDismissed: (_) async {
              await DatabaseHelper.instance.deleteFood(log['id']);
              _refreshData();
            },
            child: GestureDetector(
              onTap: () {
                FoodNutrition itemToEdit = FoodNutrition(
                  foodName: log['foodName'],
                  servingSize: "1 serving",
                  calories: log['calories'],
                  protein: log['protein'],
                  carbs: log['carbs'],
                  fat: log['fat'],
                );

                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => EditFoodScreen(
                      foodData: itemToEdit,
                      dbId: log['id'],
                      currentMealType: log['mealType'] ?? 'Lunch',
                      selectedDate: _selectedDate,
                    ),
                  ),
                ).then((_) => _refreshData());
              },
              child: Card(
                color: AppTheme.card,
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                        color: headerColor.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8)),
                    child: Icon(Icons.fastfood,
                        color: headerColor, size: 20),
                  ),
                  title: Text(log['foodName'],
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold)),
                  subtitle: Text("${log['calories']} kcal",
                      style: const TextStyle(
                          color: AppTheme.textSecondary)),
                  trailing: Text(
                      "P:${log['protein']} C:${log['carbs']} F:${log['fat']}",
                      style: const TextStyle(
                          color: AppTheme.textSecondary, fontSize: 12)),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _macroStat(String label, int value, int goal, Color color) {
    return Column(
      children: [
        Text("$value / ${goal}g",
            style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold)),
        Text(label, style: TextStyle(color: color, fontSize: 12)),
        const SizedBox(height: 4),
        SizedBox(
          width: 60,
          height: 4,
          child: LinearProgressIndicator(
            value: goal == 0 ? 0 : (value / goal).clamp(0.0, 1.0),
            backgroundColor: color.withOpacity(0.15),
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ],
    );
  }

  void _showPickerSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Wrap(
        children: [
          const SizedBox(height: 8),
          ListTile(
            leading:
                const Icon(Icons.camera_alt, color: AppTheme.neonGreen),
            title: const Text("Take Photo",
                style: TextStyle(color: Colors.white)),
            onTap: () {
              Navigator.pop(context);
              _pickImage(ImageSource.camera);
            },
          ),
          ListTile(
            leading:
                const Icon(Icons.photo_library, color: AppTheme.neonGreen),
            title: const Text("Upload from Gallery",
                style: TextStyle(color: Colors.white)),
            onTap: () {
              Navigator.pop(context);
              _pickImage(ImageSource.gallery);
            },
          ),
          ListTile(
            leading: const Icon(Icons.qr_code_scanner,
                color: AppTheme.neonGreen),
            title: const Text("Scan Barcode",
                style: TextStyle(color: Colors.white)),
            onTap: () {
              Navigator.pop(context);
              _scanBarcode();
            },
          ),
          ListTile(
            leading: const Icon(Icons.history, color: Color(0xFFFFA827)),
            title: const Text("Quick Add from History",
                style: TextStyle(color: Colors.white)),
            onTap: () {
              Navigator.pop(context);
              _showHistorySheet();
            },
          ),
        ],
      ),
    );
  }
}
