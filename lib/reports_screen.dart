import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'db_helper.dart';
import 'app_theme.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  bool _isWeekly = true;
  List<Map<String, dynamic>> _data = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final days = _isWeekly ? 7 : 30;
    final data = await DatabaseHelper.instance.getDailyTotals(days);
    setState(() {
      _data = data;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: const Text("Analytics"),
        automaticallyImplyLeading: false,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.neonGreen))
          : RefreshIndicator(
              color: AppTheme.neonGreen,
              onRefresh: _loadData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildToggle(),
                    const SizedBox(height: 20),
                    _buildCaloriesChart(),
                    const SizedBox(height: 16),
                    _buildMacroChart(),
                    const SizedBox(height: 16),
                    _buildSummaryCards(),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildToggle() {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(25),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() => _isWeekly = true);
                _loadData();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color:
                      _isWeekly ? AppTheme.neonGreen : Colors.transparent,
                  borderRadius: BorderRadius.circular(25),
                ),
                child: Center(
                  child: Text("Weekly",
                      style: TextStyle(
                        color: _isWeekly
                            ? Colors.black
                            : AppTheme.textSecondary,
                        fontWeight: FontWeight.bold,
                      )),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() => _isWeekly = false);
                _loadData();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color:
                      !_isWeekly ? AppTheme.neonGreen : Colors.transparent,
                  borderRadius: BorderRadius.circular(25),
                ),
                child: Center(
                  child: Text("Monthly",
                      style: TextStyle(
                        color: !_isWeekly
                            ? Colors.black
                            : AppTheme.textSecondary,
                        fontWeight: FontWeight.bold,
                      )),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCaloriesChart() {
    final days = _isWeekly ? 7 : 30;
    final now = DateTime.now();

    Map<String, int> dateToCalories = {};
    for (var d in _data) {
      dateToCalories[d['dateString']] = (d['totalCals'] as int?) ?? 0;
    }

    List<BarChartGroupData> bars = [];
    for (int i = days - 1; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final dateStr = date.toIso8601String().split('T')[0];
      final cals = dateToCalories[dateStr] ?? 0;

      bars.add(BarChartGroupData(
        x: days - 1 - i,
        barRods: [
          BarChartRodData(
            toY: cals.toDouble(),
            color: AppTheme.neonGreen,
            width: _isWeekly ? 20 : 6,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(4)),
          ),
        ],
      ));
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Calories",
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          SizedBox(
            height: 200,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: _getMaxCalories() * 1.2,
                barGroups: bars,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval:
                      _getMaxCalories() > 0 ? _getMaxCalories() / 4 : 500,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: AppTheme.divider,
                    strokeWidth: 0.5,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      getTitlesWidget: (value, meta) {
                        return Text(
                          value.toInt().toString(),
                          style: const TextStyle(
                              color: AppTheme.textSecondary, fontSize: 10),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: _isWeekly,
                      getTitlesWidget: (value, meta) {
                        if (!_isWeekly) return const SizedBox.shrink();
                        final date = now
                            .subtract(Duration(days: 6 - value.toInt()));
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            DateFormat('E').format(date),
                            style: const TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 10),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  double _getMaxCalories() {
    if (_data.isEmpty) return 2000;
    double max = 0;
    for (var d in _data) {
      double cals = ((d['totalCals'] as int?) ?? 0).toDouble();
      if (cals > max) max = cals;
    }
    return max > 0 ? max : 2000;
  }

  Widget _buildMacroChart() {
    int totalProt = 0, totalCarbs = 0, totalFat = 0;
    for (var d in _data) {
      totalProt += (d['totalProt'] as int?) ?? 0;
      totalCarbs += (d['totalCarbs'] as int?) ?? 0;
      totalFat += (d['totalFat'] as int?) ?? 0;
    }
    int total = totalProt + totalCarbs + totalFat;
    if (total == 0) total = 1;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "${_isWeekly ? 'Weekly' : 'Monthly'} Macro Split",
            style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 120,
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 30,
                      sections: [
                        PieChartSectionData(
                          color: AppTheme.proteinColor,
                          value: totalProt.toDouble(),
                          title:
                              '${((totalProt / total) * 100).toInt()}%',
                          radius: 20,
                          titleStyle: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.white),
                        ),
                        PieChartSectionData(
                          color: AppTheme.carbColor,
                          value: totalCarbs.toDouble(),
                          title:
                              '${((totalCarbs / total) * 100).toInt()}%',
                          radius: 20,
                          titleStyle: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.white),
                        ),
                        PieChartSectionData(
                          color: AppTheme.fatColor,
                          value: totalFat.toDouble(),
                          title:
                              '${((totalFat / total) * 100).toInt()}%',
                          radius: 20,
                          titleStyle: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _legendItem(
                      "Protein", "${totalProt}g", AppTheme.proteinColor),
                  const SizedBox(height: 8),
                  _legendItem(
                      "Carbs", "${totalCarbs}g", AppTheme.carbColor),
                  const SizedBox(height: 8),
                  _legendItem("Fat", "${totalFat}g", AppTheme.fatColor),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legendItem(String label, String value, Color color) {
    return Row(
      children: [
        Container(
            width: 10,
            height: 10,
            decoration:
                BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Text("$label: ",
            style: const TextStyle(
                color: AppTheme.textSecondary, fontSize: 13)),
        Text(value,
            style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 13)),
      ],
    );
  }

  Widget _buildSummaryCards() {
    int totalCals = 0, totalMeals = 0;
    for (var d in _data) {
      totalCals += (d['totalCals'] as int?) ?? 0;
      totalMeals += (d['mealCount'] as int?) ?? 0;
    }
    int activeDays = _data.length;
    int avgCals = activeDays > 0 ? (totalCals / activeDays).round() : 0;

    return Row(
      children: [
        Expanded(
            child: _summaryCard(
                "Avg Daily", "$avgCals", "kcal", AppTheme.neonGreen)),
        const SizedBox(width: 10),
        Expanded(
            child: _summaryCard(
                "Total Meals", "$totalMeals", "logged", AppTheme.carbColor)),
        const SizedBox(width: 10),
        Expanded(
            child: _summaryCard("Active Days", "$activeDays",
                _isWeekly ? "/ 7" : "/ 30", AppTheme.fatColor)),
      ],
    );
  }

  Widget _summaryCard(
      String label, String value, String sub, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Text(value,
              style: TextStyle(
                  color: color,
                  fontSize: 22,
                  fontWeight: FontWeight.bold)),
          Text(sub,
              style: const TextStyle(
                  color: AppTheme.textSecondary, fontSize: 12)),
          const SizedBox(height: 4),
          Text(label,
              style:
                  const TextStyle(color: Colors.white, fontSize: 11)),
        ],
      ),
    );
  }
}
