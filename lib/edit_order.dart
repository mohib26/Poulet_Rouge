
import 'package:flutter/material.dart';
import 'database/database_helper.dart';

class EditOrderScreen extends StatefulWidget {
  final Map<String, dynamic> order;

  const EditOrderScreen({
    super.key,
    required this.order,
  });

  @override
  State<EditOrderScreen> createState() =>
      _EditOrderScreenState();
}

class _EditOrderScreenState extends State<EditOrderScreen> {
  late TextEditingController budgetController;
  late DateTime selectedDate;
  late List<Map<String, dynamic>> selectedItems;

  bool busy = false;

  @override
  void initState() {
    super.initState();

    budgetController = TextEditingController(
      text: ((widget.order['target_cost'] as int) / 100)
          .toStringAsFixed(2),
    );

    selectedDate = DateTime.parse(
      widget.order['order_date'] as String,
    );

    final originalItems = List<Map<String, dynamic>>.from(
      widget.order['items'] as List,
    );

    selectedItems = originalItems.map((item) {
      return <String, dynamic>{
        'name': item['food_name'],
        'price': item['price'],
        'quantity': item['quantity'],
      };
    }).toList();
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

  // Converts the budget input into integer cents.
  int? get targetCost {
    final input = budgetController.text.trim();

    if (!RegExp(r'^\d{1,6}(\.\d{1,2})?$').hasMatch(input)) {
      return null;
    }

    final parts = input.split('.');

    return int.parse(parts[0]) * 100 +
        (parts.length == 2
            ? int.parse(parts[1].padRight(2, '0'))
            : 0);
  }

  // Calculates the cost of all selected food items.
  int get totalCost {
    return selectedItems.fold<int>(
      0,
          (sum, item) =>
      sum +
          (item['price'] as int) *
              (item['quantity'] as int),
    );
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> selectDate() async {
    if (busy) return;

    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (!mounted || picked == null) return;

    setState(() {
      selectedDate = picked;
    });
  }

  // Loads the current menu and adds a food item to the order.
  Future<void> addFood() async {
    if (busy) return;

    final budget = targetCost;

    if (budget == null || budget <= 0) {
      showMessage('Enter a valid target cost first.');
      return;
    }

    setState(() => busy = true);

    try {
      final menu = await DatabaseHelper.instance.getFoodItems();

      if (!mounted) return;

      if (menu.isEmpty) {
        showMessage('No food items available.');
        return;
      }

      final chosen = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Select Food Item'),
          children: menu.map((item) {
            return SimpleDialogOption(
              onPressed: () => Navigator.pop(context, item),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 8,
                ),
                child: Text(
                  '${item['name']} - '
                      '${formatPrice(item['price'] as int)}',
                ),
              ),
            );
          }).toList(),
        ),
      );

      if (!mounted || chosen == null) return;

      final price = chosen['price'] as int;

      if (totalCost + price > budget) {
        showMessage('Cannot select item: target cost exceeded!');
        return;
      }

      setState(() {
        final index = selectedItems.indexWhere(
              (item) =>
          item['name'] == chosen['name'] &&
              item['price'] == chosen['price'],
        );

        if (index >= 0) {
          selectedItems[index]['quantity'] =
              (selectedItems[index]['quantity'] as int) + 1;
        } else {
          selectedItems.add({
            'name': chosen['name'],
            'price': price,
            'quantity': 1,
          });
        }
      });
    } catch (e) {
      if (mounted) showMessage('Failed to load menu: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  // Reduces the quantity or removes the selected food item.
  void removeFood(int index) {
    if (busy) return;

    setState(() {
      final quantity = selectedItems[index]['quantity'] as int;

      if (quantity > 1) {
        selectedItems[index]['quantity'] = quantity - 1;
      } else {
        selectedItems.removeAt(index);
      }
    });
  }

  // Updates the saved order in SQLite.
  Future<void> saveChanges() async {
    if (busy) return;

    final budget = targetCost;

    if (budget == null || budget <= 0) {
      showMessage('Please enter a valid target cost.');
      return;
    }

    if (selectedItems.isEmpty) {
      showMessage('Select at least one food item.');
      return;
    }

    if (totalCost > budget) {
      showMessage('Order exceeds the target cost.');
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() => busy = true);

    try {
      final updated =
      await DatabaseHelper.instance.updateOrderPlan(
        id: widget.order['id'] as int,
        orderDate: formatDate(selectedDate),
        targetCost: budget,
        items: selectedItems,
      );

      if (!mounted) return;

      if (updated) {
        Navigator.pop(context, true);
      } else {
        showMessage(
          'Another order plan already exists for this date.',
        );
      }
    } catch (e) {
      if (mounted) showMessage('Update failed: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final budget = targetCost ?? 0;
    final remaining = budget - totalCost;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Edit Order Plan'),
      ),

      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: busy ? null : saveChanges,
              icon: const Icon(Icons.save),
              label: const Text('Save Changes'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD5232C),
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ),
      ),

      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Image.asset(
              'assets/poulet_rouge_logo.png',
              height: 65,
              fit: BoxFit.contain,
            ),

            const SizedBox(height: 16),

            TextField(
              controller: budgetController,
              enabled: !busy,
              keyboardType:
              const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Daily Target Cost',
                prefixText: '\$',
                border: OutlineInputBorder(),
              ),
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
                onTap: busy ? null : selectDate,
              ),
            ),

            const SizedBox(height: 12),

            Card(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Target Cost'),
                        Text(formatPrice(budget)),
                      ],
                    ),

                    const SizedBox(height: 8),

                    Row(
                      mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Cost'),
                        Text(formatPrice(totalCost)),
                      ],
                    ),

                    const Divider(),

                    Row(
                      mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Remaining Budget'),
                        Text(
                          formatPrice(remaining),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: remaining < 0
                                ? Colors.red
                                : Colors.green,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            const Text(
              'Selected Food Items',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            for (int i = 0; i < selectedItems.length; i++)
              Card(
                color: Colors.white,
                child: ListTile(
                  leading: const Icon(
                    Icons.restaurant,
                    color: Color(0xFFD5232C),
                  ),
                  title: Text(
                    selectedItems[i]['name'] as String,
                  ),
                  subtitle: Text(
                    'Quantity: ${selectedItems[i]['quantity']}'
                        ' - ${formatPrice(
                      (selectedItems[i]['price'] as int) *
                          (selectedItems[i]['quantity'] as int),
                    )}',
                  ),
                  trailing: IconButton(
                    tooltip: 'Remove one item',
                    icon: const Icon(
                      Icons.remove_circle,
                      color: Colors.red,
                    ),
                    onPressed: busy ? null : () => removeFood(i),
                  ),
                ),
              ),

            const SizedBox(height: 12),

            OutlinedButton.icon(
              onPressed: busy ? null : addFood,
              icon: const Icon(Icons.add),
              label: const Text('Add Food to Order'),
            ),
          ],
        ),
      ),
    );
  }
}
