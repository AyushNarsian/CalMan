import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_theme.dart';
import 'pdf_export.dart';
import 'health_service.dart';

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
  final _waterCtrl = TextEditingController();

  bool _healthConnected = false;
  bool _healthLoading = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _calsCtrl.text = (prefs.getInt('goal_cals') ?? 2200).toString();
      _protCtrl.text = (prefs.getInt('goal_prot') ?? 150).toString();
      _carbCtrl.text = (prefs.getInt('goal_carb') ?? 250).toString();
      _fatCtrl.text = (prefs.getInt('goal_fat') ?? 70).toString();
      _waterCtrl.text = (prefs.getInt('goal_water') ?? 8).toString();
      _healthConnected = HealthService.isAuthorized;
    });
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('goal_cals', int.tryParse(_calsCtrl.text) ?? 2200);
    await prefs.setInt('goal_prot', int.tryParse(_protCtrl.text) ?? 150);
    await prefs.setInt('goal_carb', int.tryParse(_carbCtrl.text) ?? 250);
    await prefs.setInt('goal_fat', int.tryParse(_fatCtrl.text) ?? 70);
    await prefs.setInt('goal_water', int.tryParse(_waterCtrl.text) ?? 8);

    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("Goals Saved!")));
      Navigator.pop(context, true);
    }
  }

  Future<void> _connectHealth() async {
    setState(() => _healthLoading = true);

    bool available = await HealthService.isAvailable();
    if (!available) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                "Health Connect not available. Please install it from Play Store.")));
      }
      setState(() => _healthLoading = false);
      return;
    }

    bool authorized = await HealthService.requestPermissions();
    setState(() {
      _healthConnected = authorized;
      _healthLoading = false;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        duration: Duration(seconds: authorized ? 2 : 5),
        content: Text(authorized
            ? "Connected to Health Connect!"
            : "Could not verify permissions. Make sure you allowed "
                "Nutrition and Hydration access, then tap Connect again."),
      ));
    }
  }

  void _showExportDialog() {
    final now = DateTime.now();
    int selectedYear = now.year;
    int selectedMonth = now.month;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.card,
          title: const Text("Export Monthly Report",
              style: TextStyle(color: Colors.white)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Year selector
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Year:",
                      style: TextStyle(color: AppTheme.textSecondary)),
                  DropdownButton<int>(
                    value: selectedYear,
                    dropdownColor: AppTheme.card,
                    style: const TextStyle(color: AppTheme.neonGreen),
                    items: List.generate(
                        5,
                        (i) => DropdownMenuItem(
                            value: now.year - 2 + i,
                            child: Text("${now.year - 2 + i}"))),
                    onChanged: (v) =>
                        setDialogState(() => selectedYear = v!),
                  ),
                ],
              ),
              // Month selector
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Month:",
                      style: TextStyle(color: AppTheme.textSecondary)),
                  DropdownButton<int>(
                    value: selectedMonth,
                    dropdownColor: AppTheme.card,
                    style: const TextStyle(color: AppTheme.neonGreen),
                    items: List.generate(
                        12,
                        (i) => DropdownMenuItem(
                            value: i + 1,
                            child: Text(_monthName(i + 1)))),
                    onChanged: (v) =>
                        setDialogState(() => selectedMonth = v!),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Cancel",
                  style: TextStyle(color: AppTheme.textSecondary)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                PdfExport.exportMonthlyReport(context,
                    year: selectedYear, month: selectedMonth);
              },
              child: const Text("Generate PDF"),
            ),
          ],
        ),
      ),
    );
  }

  String _monthName(int month) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return months[month - 1];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: const Text("Settings",
            style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: AppTheme.neonGreen),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ---- DAILY GOALS ----
            const Text("DAILY GOALS",
                style: TextStyle(
                    color: AppTheme.neonGreen,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5)),
            const SizedBox(height: 12),
            _inputField("Daily Calories (kcal)", _calsCtrl, AppTheme.neonGreen),
            _inputField("Protein Goal (g)", _protCtrl, AppTheme.proteinColor),
            _inputField("Carbs Goal (g)", _carbCtrl, AppTheme.carbColor),
            _inputField("Fat Goal (g)", _fatCtrl, AppTheme.fatColor),
            _inputField("Water Goal (glasses)", _waterCtrl, AppTheme.waterColor),

            const SizedBox(height: 30),

            // ---- DATA ----
            const Text("DATA",
                style: TextStyle(
                    color: AppTheme.neonGreen,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5)),
            const SizedBox(height: 12),
            _actionTile(
              icon: Icons.picture_as_pdf,
              title: "Export Monthly Report",
              subtitle: "Generate a PDF with your nutrition data",
              color: Colors.orange,
              onTap: _showExportDialog,
            ),

            const SizedBox(height: 20),

            // ---- INTEGRATIONS ----
            const Text("INTEGRATIONS",
                style: TextStyle(
                    color: AppTheme.neonGreen,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5)),
            const SizedBox(height: 12),
            _actionTile(
              icon: Icons.favorite,
              title: "Health Connect",
              subtitle: _healthConnected
                  ? "Connected — meals sync to Health Connect"
                  : "Sync your meals to Google Health Connect",
              color: _healthConnected ? AppTheme.neonGreen : AppTheme.fatColor,
              trailing: _healthLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppTheme.neonGreen))
                  : Icon(
                      _healthConnected
                          ? Icons.check_circle
                          : Icons.arrow_forward_ios,
                      color: _healthConnected
                          ? AppTheme.neonGreen
                          : AppTheme.textSecondary,
                      size: 20),
              onTap: _healthConnected ? null : _connectHealth,
            ),

            const SizedBox(height: 40),

            // ---- SAVE BUTTON ----
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _saveSettings,
                child: const Text("Save Goals"),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _inputField(
      String label, TextEditingController ctrl, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: ctrl,
        keyboardType: TextInputType.number,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: color),
          filled: true,
          fillColor: AppTheme.card,
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: color.withOpacity(0.3)),
            borderRadius: BorderRadius.circular(12),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(color: color, width: 2),
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _actionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.card,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: const TextStyle(
                          color: AppTheme.textSecondary, fontSize: 12)),
                ],
              ),
            ),
            trailing ??
                Icon(Icons.arrow_forward_ios,
                    color: AppTheme.textSecondary, size: 16),
          ],
        ),
      ),
    );
  }
}
