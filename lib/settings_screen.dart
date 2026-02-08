import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _calsCtrl = TextEditingController();
  final _protCtrl = TextEditingController();
  final _carbCtrl = TextEditingController();
  final _fatCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  // Load existing values or use defaults
  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _calsCtrl.text = (prefs.getInt('goal_cals') ?? 2200).toString();
      _protCtrl.text = (prefs.getInt('goal_prot') ?? 150).toString();
      _carbCtrl.text = (prefs.getInt('goal_carb') ?? 250).toString();
      _fatCtrl.text = (prefs.getInt('goal_fat') ?? 70).toString();
    });
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('goal_cals', int.tryParse(_calsCtrl.text) ?? 2200);
    await prefs.setInt('goal_prot', int.tryParse(_protCtrl.text) ?? 150);
    await prefs.setInt('goal_carb', int.tryParse(_carbCtrl.text) ?? 250);
    await prefs.setInt('goal_fat', int.tryParse(_fatCtrl.text) ?? 70);
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Goals Saved!")));
      Navigator.pop(context, true); // Return "true" to indicate changes were made
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1E1E1E),
      appBar: AppBar(title: const Text("Set Goals", style: TextStyle(color: Colors.white)), backgroundColor: Colors.transparent, iconTheme: const IconThemeData(color: Colors.white)),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            _inputField("Daily Calories", _calsCtrl, Colors.green),
            _inputField("Protein Goal (g)", _protCtrl, Colors.green),
            _inputField("Carbs Goal (g)", _carbCtrl, Colors.blue),
            _inputField("Fat Goal (g)", _fatCtrl, Colors.red),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                onPressed: _saveSettings,
                child: const Text("Save Goals", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _inputField(String label, TextEditingController ctrl, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: TextField(
        controller: ctrl,
        keyboardType: TextInputType.number,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: color),
          enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: color)),
          focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: color, width: 2)),
        ),
      ),
    );
  }
}