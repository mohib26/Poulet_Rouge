
import 'package:flutter/material.dart';
import 'database/database_helper.dart';
import 'order_history.dart';
import 'manage_menu.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Poulet Rouge',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFD5232C),
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F5F5),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<Map<String, dynamic>>> foodItems;

  final TextEditingController budgetController =
  TextEditingController();

  final Map<int, Map<String, dynamic>> selectedItems = {};

  DateTime selectedDate = DateTime.now();

  int targetCost = 0;
  int totalCost = 0;

  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    foodItems = DatabaseHelper.instance.getFoodItems();
  }

  @override
  void dispose() {
    budgetController.dispose();
    super.dispose();
  }

  String formatPrice(int price) {
    return '\$${(price / 100).toStringAsFixed(2)}';
  }

  String formatDate(DateTime date) {
    return '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // Validates and applies the daily budget.
  void setBudget() {
    if (isSaving) return;

    final input = budgetController.text.trim();

    if (!RegExp(r'^\d{1,6}(\.\d{1,2})?$').hasMatch(input)) {
      showMessage('Please enter a valid target cost.');
      return;
    }

    final parts = input.split('.');

    final newBudget = int.parse(parts[0]) * 100 +
        (parts.length == 2
            ? int.parse(parts[1].padRight(2, '0'))
            : 0);

    if (newBudget <= 0) {
      showMessage('Target cost must be greater than zero.');
      return;
    }

    if (newBudget < totalCost) {
      showMessage(
        'Target cost cannot be less than the selected total.',
      );
      return;
    }

    setState(() {
      targetCost = newBudget;
    });

    FocusScope.of(context).unfocus();

    showMessage('Daily budget updated successfully.');
  }

  // Allows the user to select an order date.
  Future<void> selectDate() async {
    if (isSaving) return;

    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (!mounted || picked == null || isSaving) return;

    setState(() {
      selectedDate = picked;
    });
  }

  // Selects or deselects a food item.
  void toggleFoodItem(Map<String, dynamic> item) {
    if (isSaving) return;

    final id = item['id'] as int;
    final price = item['price'] as int;

    if (selectedItems.containsKey(id)) {
      setState(() {
        selectedItems.remove(id);
        totalCost -= price;
      });

      return;
    }

    if (targetCost <= 0) {
      showMessage('Please set your daily budget first.');
      return;
    }

    if (totalCost + price > targetCost) {
      showMessage('Cannot select item: target cost exceeded!');
      return;
    }

    setState(() {
      selectedItems[id] = item;
      totalCost += price;
    });
  }

  // Saves the current order into SQLite.
  Future<void> saveOrder() async {
    if (isSaving) return;

    if (targetCost <= 0) {
      showMessage('Please set your daily budget first.');
      return;
    }

    if (selectedItems.isEmpty) {
      showMessage('Please select at least one food item.');
      return;
    }

    if (totalCost > targetCost) {
      showMessage('Order exceeds the target cost.');
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() => isSaving = true);

    try {
      final saved = await DatabaseHelper.instance.saveOrderPlan(
        orderDate: formatDate(selectedDate),
        targetCost: targetCost,
        items: selectedItems.values.toList(),
      );

      if (!mounted) return;

      if (saved) {
        showMessage('Order plan saved successfully!');
      } else {
        showMessage(
          'An order plan already exists for this date.',
        );
      }
    } catch (e) {
      if (mounted) showMessage('Failed to save order: $e');
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  // Opens the order history screen.
  void openOrderHistory() {
    FocusScope.of(context).unfocus();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const OrderHistoryScreen(),
      ),
    );
  }

  // Opens menu management and reloads the updated menu.
  Future<void> openManageMenu() async {
    FocusScope.of(context).unfocus();

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const ManageMenuScreen(),
      ),
    );

    if (!mounted) return;

    final hadSelection = selectedItems.isNotEmpty;

    setState(() {
      foodItems = DatabaseHelper.instance.getFoodItems();

      // Clears old selections to prevent outdated prices.
      selectedItems.clear();
      totalCost = 0;
    });

    if (hadSelection) {
      showMessage(
        'Menu refreshed. Please select your food items again.',
      );
    }
  }

  IconData getCategoryIcon(String category) {
    switch (category) {
      case 'Bowls':
        return Icons.rice_bowl;
      case 'Sides':
        return Icons.restaurant;
      case 'Toppings':
        return Icons.eco;
      case 'Drinks':
        return Icons.local_drink;
      default:
        return Icons.fastfood;
    }
  }

  Widget costRow(
      String label,
      int amount, {
        Color? color,
        bool bold = false,
      }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight:
              bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),

          Text(
            formatPrice(amount),
            style: TextStyle(
              color: color,
              fontWeight:
              bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final remainingBudget = targetCost - totalCost;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,

        title: const Text(
          'POULET ROUGE',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            letterSpacing: 1,
          ),
        ),

        centerTitle: true,

        actions: [
          IconButton(
            tooltip: 'Manage Menu',
            icon: const Icon(Icons.restaurant_menu),
            onPressed: isSaving ? null : openManageMenu,
          ),

          IconButton(
            tooltip: 'Order History',
            icon: const Icon(Icons.history),
            onPressed: isSaving ? null : openOrderHistory,
          ),
        ],
      ),

      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: isSaving ? null : saveOrder,
              icon: const Icon(Icons.save),
              label: Text(
                isSaving ? 'Saving...' : 'Save Order Plan',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD5232C),
                foregroundColor: Colors.white,
                textStyle: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ),
      ),

      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            const SizedBox(height: 8),

            Image.asset(
              'assets/poulet_rouge_logo.png',
              width: 120,
              height: 65,
              fit: BoxFit.contain,
            ),

            const Center(
              child: Text(
                'Plan Your Order',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFD5232C),
                ),
              ),
            ),

            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: budgetController,
                    enabled: !isSaving,
                    keyboardType:
                    const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Daily Target Cost',
                      prefixText: '\$',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),

                const SizedBox(width: 10),

                ElevatedButton(
                  onPressed: isSaving ? null : setBudget,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD5232C),
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Set'),
                ),
              ],
            ),

            const SizedBox(height: 12),

            Card(
              color: Colors.white,
              child: ListTile(
                leading: const Icon(
                  Icons.calendar_month,
                  color: Color(0xFFD5232C),
                ),
                title: const Text('Order Date'),
                subtitle: Text(formatDate(selectedDate)),
                trailing: const Icon(Icons.edit_calendar),
                onTap: isSaving ? null : selectDate,
              ),
            ),

            const SizedBox(height: 6),

            Card(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    costRow('Target Cost', targetCost),

                    costRow(
                      'Total Cost',
                      totalCost,
                      bold: true,
                    ),

                    const Divider(),

                    costRow(
                      'Remaining Budget',
                      remainingBudget,
                      color: Colors.green,
                      bold: true,
                    ),

                    const SizedBox(height: 8),

                    LinearProgressIndicator(
                      value: targetCost == 0
                          ? 0.0
                          : totalCost / targetCost,
                      color: const Color(0xFFD5232C),
                      backgroundColor: Colors.grey.shade200,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Our Menu',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                Text('${selectedItems.length} selected'),
              ],
            ),

            const SizedBox(height: 8),

            FutureBuilder<List<Map<String, dynamic>>>(
              future: foodItems,
              builder: (context, snapshot) {
                if (snapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(30),
                    child: Center(
                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Database error: ${snapshot.error}',
                    ),
                  );
                }

                final items = snapshot.data ?? [];

                if (items.isEmpty) {
                  return const Center(
                    child: Text('No food items available.'),
                  );
                }

                return Column(
                  children: items.map((item) {
                    final isSelected =
                    selectedItems.containsKey(item['id']);

                    return Card(
                      color: isSelected
                          ? const Color(0xFFFFE5E5)
                          : Colors.white,

                      child: ListTile(
                        onTap: isSaving
                            ? null
                            : () => toggleFoodItem(item),

                        leading: CircleAvatar(
                          backgroundColor:
                          const Color(0xFFFFE5E5),
                          child: Icon(
                            getCategoryIcon(
                              item['category'] as String,
                            ),
                            color: const Color(0xFFD5232C),
                          ),
                        ),

                        title: Text(
                          item['name'] as String,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        subtitle: Text(
                          '${item['category']} - '
                              '${formatPrice(item['price'] as int)}',
                        ),

                        trailing: Checkbox(
                          value: isSelected,
                          activeColor: const Color(0xFFD5232C),
                          onChanged: isSaving
                              ? null
                              : (_) => toggleFoodItem(item),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
