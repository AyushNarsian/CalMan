import 'dart:convert';

class FoodNutrition {
  String foodName;
  String servingSize;
  int itemCount;
  int calories;
  int protein;
  int carbs;
  int fat;

  FoodNutrition({
    required this.foodName,
    required this.servingSize,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
      this.itemCount = 1, // Default to 1 item if not specified
  });

  // Factory constructor to create an object from JSON
  factory FoodNutrition.fromJson(String jsonString) {
    // 1. Remove Markdown wrappers (```json ... ```)
    String cleanJson = jsonString.replaceAll(RegExp(r'```json|```'), '').trim();

    // 2. BAND-AID FIX: If Gemini uses single quotes, try to swap them to double quotes.
    // (This is a simple fix; strict Prompting is better, but this helps)
    if (cleanJson.contains("'")) {
       // This regex replaces single quotes around keys/values with double quotes
       // while trying to preserve apostrophes inside words (like "Chef's Salad")
       cleanJson = cleanJson.replaceAllMapped(
         RegExp(r"(?<!\w)'|'(?!\w)"), 
         (match) => '"'
       );
    }

    try {
      Map<String, dynamic> map = jsonDecode(cleanJson);

      return FoodNutrition(
        foodName: map['food_name'] ?? 'Unknown Food',
        servingSize: map['serving_size'] ?? '1 serving',
        calories: map['calories'] is int ? map['calories'] : 0,
        protein: map['protein'] is int ? map['protein'] : 0,
        carbs: map['carbs'] is int ? map['carbs'] : 0,
        fat: map['fat'] is int ? map['fat'] : 0,
      );
    } catch (e) {
      // If parsing fails, return a default "Error" object so the app doesn't crash
      print("JSON Parsing Error: $e \nRaw String: $jsonString");
      return FoodNutrition(
        foodName: "Error Parsing Data",
        servingSize: "-",
        calories: 0,
        protein: 0,
        carbs: 0,
        fat: 0,
      );
    }
  }// ... existing code ...

  // NEW: Helper to parse a LIST of items
  static List<FoodNutrition> parseList(String jsonString) {
    String cleanJson = jsonString.replaceAll(RegExp(r'```json|```'), '').trim();
    
    // Fix single quotes if present
    if (cleanJson.contains("'")) {
       cleanJson = cleanJson.replaceAllMapped(RegExp(r"(?<!\w)'|'(?!\w)"), (match) => '"');
    }

    try {
      // Decode as a List
      List<dynamic> list = jsonDecode(cleanJson);
      
      // Map each item in the list to a FoodNutrition object
      return list.map((item) => FoodNutrition(
        foodName: item['food_name'] ?? 'Unknown',
        servingSize: item['serving_size'] ?? '1 serving',
        calories: item['calories'] is int ? item['calories'] : 0,
        protein: item['protein'] is int ? item['protein'] : 0,
        carbs: item['carbs'] is int ? item['carbs'] : 0,
        fat: item['fat'] is int ? item['fat'] : 0,
      )).toList();
    } catch (e) {
      print("Error parsing list: $e");
      return [];
    }
  }
}