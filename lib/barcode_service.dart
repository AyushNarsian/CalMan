import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'food_model.dart';
import 'barcode_scanner_screen.dart'; // Import the new screen

class BarcodeService {
  /// Scan a barcode and fetch nutrition data
  static Future<FoodNutrition?> scanAndFetch(BuildContext context) async {
    // 1. Navigate to the Scanner Screen and wait for a result
    final String? barcode = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const BarcodeScannerScreen()),
    );

    // If user pressed back or didn't scan anything
    if (barcode == null || barcode.isEmpty) return null;

    // 2. Fetch from OpenFoodFacts API
    return await fetchFromOpenFoodFacts(barcode);
  }

  /// Fetch nutrition data from OpenFoodFacts by barcode number
  static Future<FoodNutrition?> fetchFromOpenFoodFacts(String barcode) async {
    try {
      final url = Uri.parse(
          'https://world.openfoodfacts.org/api/v0/product/$barcode.json');
      
      final response = await http.get(url, headers: {
        'User-Agent': 'CalMan/1.0 (Flutter App)',
      });

      if (response.statusCode != 200) return null;

      final data = jsonDecode(response.body);
      if (data['status'] != 1 || data['product'] == null) return null;

      final product = data['product'];
      final nutriments = product['nutriments'] ?? {};

      String name = product['product_name'] ??
          product['generic_name'] ??
          'Unknown Product';

      // Parsing Logic (Safe conversions)
      int calories = _toInt(nutriments['energy-kcal_serving'] ??
          nutriments['energy-kcal_100g'] ??
          0);
      int protein = _toInt(
          nutriments['proteins_serving'] ?? nutriments['proteins_100g'] ?? 0);
      int carbs = _toInt(nutriments['carbohydrates_serving'] ??
          nutriments['carbohydrates_100g'] ??
          0);
      int fat =
          _toInt(nutriments['fat_serving'] ?? nutriments['fat_100g'] ?? 0);

      return FoodNutrition(
        foodName: name,
        servingSize: product['serving_size'] ?? '100g',
        calories: calories,
        protein: protein,
        carbs: carbs,
        fat: fat,
      );
    } catch (e) {
      debugPrint("OpenFoodFacts Error: $e");
      return null;
    }
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is double) return value.round();
    if (value is String) return double.tryParse(value)?.round() ?? 0;
    return 0;
  }
}