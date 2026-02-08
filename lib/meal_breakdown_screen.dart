import 'package:flutter/material.dart';
import 'food_model.dart';
import 'db_helper.dart';
import 'app_theme.dart';

class MealBreakdownScreen extends StatefulWidget {
  final List<FoodNutrition> items;
  final DateTime? selectedDate;

  const MealBreakdownScreen({super.key, required this.items, this.selectedDate});

  @override
  State<MealBreakdownScreen> createState() => _MealBreakdownScreenState();
}

class _MealBreakdownScreenState extends State<MealBreakdownScreen> {
  // We make a local copy so we can edit/delete items
  late List<FoodNutrition> _items;
    String _selectedMealType = 'Lunch'; // Default
  final List<String> _mealTypes = ['Breakfast', 'Lunch', 'Dinner', 'Snacks'];
  @override
  void initState() {
    super.initState();
    _items = widget.items;
  }

  // Calculate live totals
  int get totalCalories => _items.fold(0, (sum, item) => sum + item.calories);

  // Save everything at once
  Future<void> _logAllMeals() async {
    String dateString = widget.selectedDate?.toIso8601String().split('T')[0] ?? DateTime.now().toIso8601String().split('T')[0];
    for (var item in _items) {
      await DatabaseHelper.instance.insertFood({
        'foodName': item.foodName,
        'calories': item.calories,
        'protein': item.protein,
        'carbs': item.carbs,
        'fat': item.fat,
        'dateString': dateString,
        'mealType': _selectedMealType,
      });
    }
    if (mounted) Navigator.pop(context);
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: const Text("Edit Meal Content", style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.transparent,
        iconTheme: const IconThemeData(color: AppTheme.neonGreen),
      ),
      body: Column(
        children: [
          // 1. Summary Header with Meal Type Selection
          Container(
            padding: const EdgeInsets.all(20),
            color: AppTheme.card,
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Total Meal", style: TextStyle(color: Colors.grey, fontSize: 18)),
                    Text("$totalCalories kcal", style: const TextStyle(color: AppTheme.neonGreen, fontSize: 24, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Meal Type:", style: TextStyle(color: Colors.grey)),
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
              ],
            ),
          ),

          // 2. The List of Items
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _items.length,
              itemBuilder: (context, index) {
                final item = _items[index];
                return Dismissible(
                  key: UniqueKey(),
                  direction: DismissDirection.endToStart,
                  background: Container(color: Colors.red, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 20), child: const Icon(Icons.delete, color: Colors.white)),
                  onDismissed: (_) {
                    setState(() => _items.removeAt(index));
                  },
                  child: Card(
                    color: const Color(0xFF222222),
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Header: Name and Kcal
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(child: TextFormField(
                                initialValue: item.foodName,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                                decoration: const InputDecoration(border: InputBorder.none, isDense: true),
                                onChanged: (val) => item.foodName = val,
                              )),
                              Text("${item.calories} kcal", style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
                            ],
                          ),
                          
                          const Divider(color: Colors.grey),

                          // Macros Row (Editable)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _miniEditor("Prot", item.protein, (val) => setState(() => item.protein = val), Colors.green),
                              _miniEditor("Carbs", item.carbs, (val) => setState(() => item.carbs = val), Colors.blue),
                              _miniEditor("Fat", item.fat, (val) => setState(() => item.fat = val), Colors.red),
                            ],
                          ),

                          // NEW: Quantity Counter
                          Container(
                            decoration: BoxDecoration(color: Colors.grey[800], borderRadius: BorderRadius.circular(8)),
                            child: Row(
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.remove, size: 16, color: Colors.white),
                                  onPressed: () {
                                    if (item.itemCount > 1) {
                                      setState(() {
                                        // Calculate unit calories before reducing
                                        double unitCals = item.calories / item.itemCount;
                                        item.itemCount--;
                                        item.calories = (unitCals * item.itemCount).round();
                                        // Do the same for macros if you want
                                      });
                                    }
                                  },
                                ),
                                Text("${item.itemCount}", style: const TextStyle(color: Colors.white)),
                                IconButton(
                                  icon: const Icon(Icons.add, size: 16, color: Colors.white),
                                  onPressed: () {
                                    setState(() {
                                      double unitCals = item.calories / item.itemCount;
                                      item.itemCount++;
                                      item.calories = (unitCals * item.itemCount).round();
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // 3. Save Button
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.neonGreen),
                onPressed: _logAllMeals,
                child: Text("Log ${_items.length} Items", style: const TextStyle(fontSize: 18, color: Colors.black, fontWeight: FontWeight.bold)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Helper widget for small macro edits
  Widget _miniEditor(String label, int value, Function(int) onChanged, Color color) {
    return Row(
      children: [
        Text("$label: ", style: TextStyle(color: color, fontSize: 12)),
        SizedBox(
          width: 30,
          child: TextFormField(
            initialValue: value.toString(),
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: const InputDecoration(border: InputBorder.none, isDense: true),
            onChanged: (val) => onChanged(int.tryParse(val) ?? 0),
          ),
        ),
      ],
    );
  }
}