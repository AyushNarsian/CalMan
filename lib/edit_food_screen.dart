import 'package:flutter/material.dart';
import 'food_model.dart';
import 'db_helper.dart';
import 'app_theme.dart';

class EditFoodScreen extends StatefulWidget {
  final FoodNutrition foodData;
  final int? dbId;
  final String? currentMealType; // NEW: Pass the current meal type when editing
  final DateTime? selectedDate; // NEW: Pass the selected date

  const EditFoodScreen({super.key, required this.foodData, this.dbId, this.currentMealType, this.selectedDate});

  @override
  State<EditFoodScreen> createState() => _EditFoodScreenState();
}

class _EditFoodScreenState extends State<EditFoodScreen> {
  double _quantity = 1.0;
  String _selectedMealType = 'Lunch'; // Default
final List<String> _mealTypes = ['Breakfast', 'Lunch', 'Dinner', 'Snacks'];
  // We keep the "Base" values (per 1 serving) stored separately
  // so we can recalculate correctly if the slider moves.
  late int _baseCalories;
  late int _baseProtein;
  late int _baseCarbs;
  late int _baseFat;

  late TextEditingController _nameController;
  late TextEditingController _calsController;
  late TextEditingController _proteinController;
  late TextEditingController _carbsController;
  late TextEditingController _fatController;

  @override
  void initState() {
    super.initState();
    // 1. Store the original "per serving" values
    _baseCalories = widget.foodData.calories;
    _baseProtein = widget.foodData.protein;
    _baseCarbs = widget.foodData.carbs;
    _baseFat = widget.foodData.fat;

    // 2. Initialize meal type from existing data
    if (widget.currentMealType != null) {
      _selectedMealType = widget.currentMealType!;
    }

    // 3. Initialize controllers with the current values
    _nameController = TextEditingController(text: widget.foodData.foodName);
    _calsController = TextEditingController(text: _baseCalories.toString());
    _proteinController = TextEditingController(text: _baseProtein.toString());
    _carbsController = TextEditingController(text: _baseCarbs.toString());
    _fatController = TextEditingController(text: _baseFat.toString());
  }


  // Update base values when user manually types a number
  void _onManualEdit(String value, String nutrientType) {
    if (value.isEmpty) return;
    int newValue = int.tryParse(value) ?? 0;
    
    setState(() {
      // Reverse calculate: NewBase = NewTotal / CurrentMultiplier
      // We use .round() to keep it clean
      int newBase = (newValue / _quantity).round();

      switch (nutrientType) {
        case 'calories':
          _baseCalories = newBase;
          break;
        case 'protein':
          _baseProtein = newBase;
          break;
        case 'carbs':
          _baseCarbs = newBase;
          break;
        case 'fat':
          _baseFat = newBase;
          break;
      }
    });
  }

  // This function updates the text fields when the slider moves
  void _updateValuesFromSlider(double newQty) {
    setState(() {
      _quantity = newQty;
      _calsController.text = (_baseCalories * newQty).round().toString();
      _proteinController.text = (_baseProtein * newQty).round().toString();
      _carbsController.text = (_baseCarbs * newQty).round().toString();
      _fatController.text = (_baseFat * newQty).round().toString();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Matching your Dark/Green Theme request slightly
      backgroundColor: AppTheme.bg, 
      appBar: AppBar(
        title: const Text("Edit Details", style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.transparent,
        iconTheme: const IconThemeData(color: AppTheme.neonGreen),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Thumbnail (Optional, if you passed it)
            
            // 1. Name Field
            const Text("Food Name", style: TextStyle(color: Colors.grey)),
            TextField(
              controller: _nameController,
              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(
                border: InputBorder.none,
                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: AppTheme.neonGreen)),
              ),
            ),
            
            const SizedBox(height: 30),

            // 2. Serving Slider
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Serving Size", style: TextStyle(color: Colors.white, fontSize: 18)),
                Text("${_quantity.toStringAsFixed(1)}x", style: const TextStyle(color: AppTheme.neonGreen, fontSize: 18, fontWeight: FontWeight.bold)),
              ],
            ),
            Slider(
              value: _quantity,
              min: 0.5,
              max: 5.0,
              divisions: 9,
              activeColor: AppTheme.neonGreen,
              onChanged: _updateValuesFromSlider,
            ),

            const SizedBox(height: 30),

            // 3. Meal Type Selection
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Meal Type:", style: TextStyle(color: Colors.white, fontSize: 18)),
                DropdownButton<String>(
                  value: _selectedMealType,
                  dropdownColor: AppTheme.card,
                  style: const TextStyle(color: AppTheme.neonGreen),
                  items: _mealTypes.map((String type) {
                    return DropdownMenuItem<String>(
                      value: type,
                      child: Text(type),
                    );
                  }).toList(),
                  onChanged: (String? newValue) {
                    setState(() {
                      _selectedMealType = newValue!;
                    });
                  },
                ),
              ],
            ),

            const SizedBox(height: 30),

            // 4. Editable Macros Grid
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              childAspectRatio: 1.5,
              crossAxisSpacing: 15,
              mainAxisSpacing: 15,
              children: [
                _buildMacroCard("Calories", _calsController, Colors.orange),
                _buildMacroCard("Protein (g)", _proteinController, Colors.green),
                _buildMacroCard("Carbs (g)", _carbsController, Colors.blue),
                _buildMacroCard("Fats (g)", _fatController, Colors.red),
              ],
            ),

            const SizedBox(height: 40),

            // 4. Save Button
            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.neonGreen,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () async {
                  Map<String, dynamic> mealData = {
                    'foodName': _nameController.text,
                    'calories': int.parse(_calsController.text),
                    'protein': int.parse(_proteinController.text),
                    'carbs': int.parse(_carbsController.text),
                    'fat': int.parse(_fatController.text),
                    'dateString': widget.selectedDate?.toIso8601String().split('T')[0] ?? DateTime.now().toIso8601String().split('T')[0],
                    'mealType': _selectedMealType,
                  };

                  if (widget.dbId != null) {
                    // UPDATE EXISTING
                    mealData['id'] = widget.dbId; // Add the ID so DB knows what to update
                    await DatabaseHelper.instance.updateFood(mealData);
                  } else {
                    // INSERT NEW
                    await DatabaseHelper.instance.insertFood(mealData);
                  }

                  if (context.mounted) {
                    Navigator.popUntil(context, (route) => route.isFirst);
                  }
                },
                child: const Text("Log Meal", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMacroCard(String label, TextEditingController controller, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          const Spacer(),
          TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
            decoration: const InputDecoration(border: InputBorder.none, isDense: true),
            // NEW: Listen for changes
            onChanged: (val) => _onManualEdit(val, label.toLowerCase().split(' ')[0]), // 'calories', 'protein', etc.
          ),
        ],
      ),
    );
  }
}