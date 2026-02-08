import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'settings_screen.dart';
// Remove 'getTodayLogs' calls and replace with new logic below

import 'meal_breakdown_screen.dart';

import 'db_helper.dart';
import 'food_model.dart';
import 'edit_food_screen.dart';


void main() {
  runApp(const CalManApp());
}

class CalManApp extends StatelessWidget {
  const CalManApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CalMan',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
      ),
      // We are pointing to DashboardScreen, NOT MyHomePage
      home: const DashboardScreen(),
    );
  }
}

// ... imports remain the same (make sure you import 'db_helper.dart')


class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // --- STATE VARIABLES ---
  File? _selectedImage;
  bool _isAnalyzing = false;
  final String _apiKey = 'AIzaSyDyeD5NIkAd2IG8Tm4ma5iU3u3O9m8v9Qc'; // <--- KEEP YOUR KEY HERE

  // Database State
  List<Map<String, dynamic>> _todayLogs = [];
  int _totalCalories = 0;
  int _totalProtein = 0;
  int _totalCarbs = 0;
  int _totalFat = 0;
  // Replace 'final int _dailyGoal = 2200;' with these:
int _dailyGoal = 2200; 
int _protGoal = 150;
int _carbGoal = 250;
int _fatGoal = 70;

final TextEditingController _textInputCtrl = TextEditingController(); // NEW

DateTime _selectedDate = DateTime.now(); // NEW: Track which day we are looking at

  @override
  void initState() {
    super.initState();
    _refreshData(); // Load data when app starts
  }

  // --- DATABASE LOGIC ---
Future<void> _refreshData() async {
  // 1. Load Goals
  final prefs = await SharedPreferences.getInstance();
  setState(() {
    _dailyGoal = prefs.getInt('goal_cals') ?? 2200;
    _protGoal = prefs.getInt('goal_prot') ?? 150;
    _carbGoal = prefs.getInt('goal_carb') ?? 250;
    _fatGoal = prefs.getInt('goal_fat') ?? 70;
  });

  // 2. Load Logs for SELECTED Date
  String dateStr = _selectedDate.toIso8601String().split('T')[0];
  final logs = await DatabaseHelper.instance.getLogsByDate(dateStr); // Use new DB method

  // 3. Calc Totals (Same as before)
  int cals = 0, prot = 0, carb = 0, fat = 0;
  for (var log in logs) {
    cals += (log['calories'] as int);
    prot += (log['protein'] as int);
    carb += (log['carbs'] as int);
    fat += (log['fat'] as int);
  }

  setState(() {
    _todayLogs = logs;
    _totalCalories = cals;
    _totalProtein = prot;
    _totalCarbs = carb;
    _totalFat = fat;
  });
}


Future<void> _selectDate() async {
  final picked = await showDatePicker(
    context: context,
    initialDate: _selectedDate,
    firstDate: DateTime(2020),
    lastDate: DateTime(2030),
    builder: (context, child) {
      return Theme(
        data: ThemeData.dark().copyWith(
          colorScheme: const ColorScheme.dark(primary: Colors.green, onPrimary: Colors.black),
        ),
        child: child!,
      );
    },
  );
  if (picked != null && picked != _selectedDate) {
    setState(() => _selectedDate = picked);
    _refreshData(); // Reload data for the new date
  }
}



  // --- IMAGE & AI LOGIC (Kept mostly the same) ---
  Future<void> _pickImage(ImageSource source) async {
    // ... (Use your existing compress code here) ...
    // Note: For brevity, I am assuming you kept your working _pickImage logic 
    // from the previous step. Just ensure it sets _selectedImage.
     try {
      final XFile? pickedFile = await ImagePicker().pickImage(source: source);
      if (pickedFile != null) {
        // Simple file set for now (add your compression back if you wish)
        setState(() => _selectedImage = File(pickedFile.path));
        // Auto-trigger analysis when photo is picked
        _analyzeFood(); 
      }
    } catch (e) {
      print("Error: $e");
    }
  }



  void _showHistorySheet() async {
    final history = await DatabaseHelper.instance.getHistory();
    
    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      isScrollControlled: true, // Allow it to be taller
      builder: (ctx) => SizedBox(
        height: 500,
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Text("Recent Meals", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: history.length,
                itemBuilder: (ctx, index) {
                  final item = history[index];
                  return ListTile(
                    leading: const Icon(Icons.fastfood, color: Colors.grey),
                    title: Text(item['foodName'], style: const TextStyle(color: Colors.white)),
                    subtitle: Text("${item['calories']} kcal", style: const TextStyle(color: Colors.green)),
                    trailing: const Icon(Icons.add_circle, color: Colors.green),
                    onTap: () async {
                      // ADD TO CURRENT SELECTED DATE
                      await DatabaseHelper.instance.insertFood({
                        'foodName': item['foodName'],
                        'calories': item['calories'],
                        'protein': item['protein'],
                        'carbs': item['carbs'],
                        'fat': item['fat'],
                        'dateString': _selectedDate.toIso8601String().split('T')[0], // Uses the date you selected in calendar
                        'mealType': 'Lunch', // Default to Lunch when adding from history
                      });
                      
                      Navigator.pop(ctx);
                      _refreshData(); // Update dashboard
                      
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text("Added ${item['foodName']} to log")),
                      );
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

  Future<void> _analyzeFood() async {
    // 1. Validation: Require at least Text OR Image
    String userText = _textInputCtrl.text.trim();
    if (_selectedImage == null && userText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please type a food or take a photo.")));
      return;
    }

    setState(() => _isAnalyzing = true);

    try {
      final model = GenerativeModel(model: 'gemini-2.5-flash', apiKey: _apiKey);
      final List<Part> parts = [];

      // 2. The Hybrid Prompt (Merging your logic with Text Support)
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

      // 3. Add the Image (if it exists)
      if (_selectedImage != null) {
        final imageBytes = await _selectedImage!.readAsBytes();
        parts.add(DataPart('image/jpeg', imageBytes));
      }

      // 4. Send to Gemini
      final response = await model.generateContent([Content.multi(parts)]);

      if (response.text != null) {
        List<FoodNutrition> mealItems = FoodNutrition.parseList(response.text!);
        
        if (mounted && mealItems.isNotEmpty) {
           _textInputCtrl.clear(); 
           
           Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => MealBreakdownScreen(items: mealItems)),
          ).then((_) {
            _refreshData();
            setState(() => _selectedImage = null); 
          }); 
        }
      }
    } catch (e) {
      print("Error: $e");
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      setState(() => _isAnalyzing = false);
    }
  }

  // 1. Helper to find logs for a specific meal type (e.g., "Lunch")
  List<Map<String, dynamic>> _getLogsFor(String type) {
    return _todayLogs.where((log) => log['mealType'] == type).toList();
  }

  // 2. Helper to build the UI for one section
  Widget _buildMealSection(String title, Color headerColor) {
    final logs = _getLogsFor(title);

    // If no food in this section, hide it completely
    if (logs.isEmpty) return const SizedBox.shrink(); 

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The Section Header (e.g., "Breakfast")
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(
            title, 
            style: TextStyle(color: headerColor, fontSize: 18, fontWeight: FontWeight.bold)
          ),
        ),
        
        // The List of Cards for this section
        ...logs.map((log) {
          return Dismissible(
            key: Key(log['id'].toString()),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 20),
              color: Colors.red,
              child: const Icon(Icons.delete, color: Colors.white),
            ),
            onDismissed: (_) async {
              await DatabaseHelper.instance.deleteFood(log['id']);
              _refreshData(); // Refresh UI
            },
            child: GestureDetector(
              onTap: () {
                // Prepare object for editing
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
                      dbId: log['id'], // Pass ID for update
                      currentMealType: log['mealType'] ?? 'Lunch', // Pass current meal type
                      selectedDate: _selectedDate, // Pass selected date
                    ),
                  ),
                ).then((_) => _refreshData());
              },
              child: Card(
                color: const Color(0xFF2C2C2C),
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: headerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(8)),
                    child: Icon(Icons.fastfood, color: headerColor, size: 20),
                  ),
                  title: Text(log['foodName'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  subtitle: Text("${log['calories']} kcal", style: const TextStyle(color: Colors.grey)),
                  trailing: Text("P:${log['protein']} C:${log['carbs']} F:${log['fat']}", style: const TextStyle(color: Colors.grey, fontSize: 12)),
                ),
              ),
            ),
          );
        }).toList(),
      ],
    );
  }

  // --- THE NEW UI ---
  @override
  Widget build(BuildContext context) {
    // Calculate progress (0.0 to 1.0)
    double progress = _totalCalories / _dailyGoal;
    if (progress > 1.0) progress = 1.0;

    return Scaffold(
      backgroundColor: const Color(0xFF1E1E1E), // Dark Background
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Nutrition Dashboard", style: TextStyle(color: Colors.white, fontSize: 16)),
            Text(
              _selectedDate.toIso8601String().split('T')[0], // Show YYYY-MM-DD
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_month, color: Colors.green),
            onPressed: _selectDate,
          ),
          IconButton(
            icon: const Icon(Icons.settings, color: Colors.white),
            onPressed: () async {
              // Wait for user to save settings, then refresh
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
              _refreshData();
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. TOP CARD: Daily Progress
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2C2C2C),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Daily Progress", style: TextStyle(color: Colors.grey)),
                      Text("${(progress * 100).toInt()}% Goal", style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text("$_totalCalories / $_dailyGoal kcal", style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 15),
                  LinearProgressIndicator(
                    value: progress,
                    backgroundColor: Colors.grey[800],
                    color: Colors.green, // Neon Green
                    minHeight: 10,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  const SizedBox(height: 20),
                  // Macros Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _macroStat("Protein", _totalProtein, _protGoal, Colors.green),
                      _macroStat("Carbs", _totalCarbs, _carbGoal, Colors.blue),
                      _macroStat("Fats", _totalFat, _fatGoal, Colors.red),
                    ],
                  )
                ],
              ),
            ),




            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF2C2C2C),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: Colors.grey.shade800),
              ),
              child: Row(
                children: [
                  // 1. Text Input
                  Expanded(
                    child: TextField(
                      controller: _textInputCtrl,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        hintText: "Type '2 eggs' or add hint...",
                        hintStyle: TextStyle(color: Colors.grey),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 15),
                      ),
                    ),
                  ),

                  // 2. Camera Button (Small Icon)
                  IconButton(
                    icon: Icon(
                      Icons.camera_alt, 
                      color: _selectedImage != null ? Colors.green : Colors.grey
                    ),
                    onPressed: _showPickerSheet, // Opens your existing Camera/Gallery sheet
                  ),

                  // 3. Send/Analyze Button
                  Container(
                    decoration: const BoxDecoration(
                      color: Colors.green,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: _isAnalyzing 
                        ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black)) 
                        : const Icon(Icons.send, color: Colors.black),
                      onPressed: _isAnalyzing ? null : _analyzeFood, // Call analyze
                    ),
                  ),
                ],
              ),
            ),

            // Optional: Show a preview if an image is selected but not sent yet
            if (_selectedImage != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.file(_selectedImage!, height: 100, width: 100, fit: BoxFit.cover),
                    ),
                    Positioned(
                      right: 0,
                      child: IconButton(
                        icon: const Icon(Icons.close, color: Colors.white, size: 20),
                        onPressed: () => setState(() => _selectedImage = null), // Remove image
                      ),
                    )
                  ],
                ),
              ),

            const SizedBox(height: 20),
            
            // 3. BOTTOM: Meals by Category
            Expanded(
              child: _todayLogs.isEmpty
                ? const Center(child: Text("No meals logged today.", style: TextStyle(color: Colors.grey)))
                : ListView(
                    children: [
                      _buildMealSection("Breakfast", Colors.orange),
                      _buildMealSection("Lunch", Colors.yellow),
                      _buildMealSection("Dinner", Colors.purple),
                      _buildMealSection("Snacks", Colors.pink),
                    ],
                  ),
            ),
          ],
        ),
      ),
    );
  }

  // Helper for Macro Stats
  // UPDATED: Now accepts a 'goal' parameter to show progress
  Widget _macroStat(String label, int value, int goal, Color color) {
    return Column(
      children: [
        // Display "Current / Goal g"
        Text("$value / ${goal}g", style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
        Text(label, style: TextStyle(color: color, fontSize: 12)),
        const SizedBox(height: 4),
        // Mini Progress Bar for each macro
        SizedBox(
          width: 60,
          height: 4,
          child: LinearProgressIndicator(
            value: goal == 0 ? 0 : (value / goal).clamp(0.0, 1.0), // Prevent crash if goal is 0
            backgroundColor: color.withOpacity(0.2),
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        )
      ],
    );
  }

  // Helper for Bottom Sheet (Camera/Gallery)
  void _showPickerSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF2C2C2C),
      builder: (_) => Wrap(
        children: [
          ListTile(
            leading: const Icon(Icons.camera_alt, color: Colors.white),
            title: const Text("Take Photo", style: TextStyle(color: Colors.white)),
            onTap: () { Navigator.pop(context); _pickImage(ImageSource.camera); },
          ),
          ListTile(
            leading: const Icon(Icons.photo_library, color: Colors.white),
            title: const Text("Upload from Gallery", style: TextStyle(color: Colors.white)),
            onTap: () { Navigator.pop(context); _pickImage(ImageSource.gallery); },
          ),
          // Inside _showPickerSheet in main.dart
          ListTile(
            leading: const Icon(Icons.history, color: Colors.white),
            title: const Text("Quick Add from History", style: TextStyle(color: Colors.white)),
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