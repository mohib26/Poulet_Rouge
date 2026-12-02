
import 'package:flutter/material.dart';
import 'database/database_helper.dart';
import 'edit_order.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() =>
      _OrderHistoryScreenState();
}

class _OrderHistoryScreenState
    extends State<OrderHistoryScreen> {
  late Future<List<Map<String, dynamic>>> orders;
  DateTime? searchDate;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    orders = DatabaseHelper.instance.getOrderPlans();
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // Searches the database for a selected date.
  Future<void> searchByDate() async {
    if (busy) return;

    final picked = await showDatePicker(
      context: context,
      initialDate: searchDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (!mounted || picked == null) return;

    setState(() {
      searchDate = picked;

      orders = DatabaseHelper.instance.getOrderPlans(
        orderDate: formatDate(picked),
      );
    });
  }

  // Removes the search filter.
  void showAllOrders() {
    setState(() {
      searchDate = null;
      orders = DatabaseHelper.instance.getOrderPlans();
    });
  }

  // Refreshes orders using the current search filter.
  void refreshOrders() {
    setState(() {
      orders = DatabaseHelper.instance.getOrderPlans(
        orderDate: searchDate == null
            ? null
            : formatDate(searchDate!),
      );
    });
  }

  // Opens the order editing screen.
  Future<void> editOrder(Map<String, dynamic> order) async {
    if (busy) return;

    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => EditOrderScreen(order: order),
      ),
    );

    if (!mounted) return;

    if (updated == true) {
      showAllOrders();
      showMessage('Order plan updated successfully!');
    }
  }

  // Requests confirmation and deletes a saved order.
  Future<void> deleteOrder(Map<String, dynamic> order) async {
    if (busy) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Order Plan'),
        content: Text(
          'Delete the order for ${order['order_date']}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),

          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) return;

    setState(() => busy = true);

    try {
      await DatabaseHelper.instance.deleteOrderPlan(
        order['id'] as int,
      );

      if (!mounted) return;

      refreshOrders();
      showMessage('Order plan deleted successfully!');
    } catch (e) {
      if (mounted) showMessage('Delete failed: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget costRow(
      String label,
      int amount, {
        Color? color,
      }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(
            formatPrice(amount),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text(
          'Order History',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),

      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 12),

            Image.asset(
              'assets/poulet_rouge_logo.png',
              width: 120,
              height: 65,
              fit: BoxFit.contain,
            ),

            const SizedBox(height: 10),

            const Text(
              'Your Saved Orders',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Color(0xFFD5232C),
              ),
            ),

            const SizedBox(height: 16),

            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
              ),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: busy ? null : searchByDate,
                  icon: const Icon(Icons.calendar_month),
                  label: const Text('Search by Date'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD5232C),
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ),

            TextButton(
              onPressed: busy ? null : showAllOrders,
              child: const Text('Show All Orders'),
            ),

            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                searchDate == null
                    ? 'All orders - newest first'
                    : 'Results for ${formatDate(searchDate!)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

            if (busy) const LinearProgressIndicator(),

            Expanded(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: orders,
                builder: (context, snapshot) {
                  if (snapshot.connectionState ==
                      ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(),
                    );
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        'Database error: ${snapshot.error}',
                      ),
                    );
                  }

                  final plans = snapshot.data ?? [];

                  if (plans.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.receipt_long,
                              size: 70,
                              color: Colors.grey,
                            ),

                            const SizedBox(height: 12),

                            Text(
                              searchDate == null
                                  ? 'No saved order plans.'
                                  : 'No order plan found for '
                                  '${formatDate(searchDate!)}.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 17,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: plans.length,
                    itemBuilder: (context, index) {
                      final plan = plans[index];

                      final items =
                      List<Map<String, dynamic>>.from(
                        plan['items'] as List,
                      );

                      final budget = plan['target_cost'] as int;
                      final total = plan['total_cost'] as int;

                      final quantity = items.fold<int>(
                        0,
                            (sum, item) =>
                        sum + (item['quantity'] as int),
                      );

                      return Card(
                        color: Colors.white,
                        margin: const EdgeInsets.only(bottom: 12),

                        child: ExpansionTile(
                          key: ValueKey(
                            '${plan['id']}-${searchDate != null}',
                          ),

                          initiallyExpanded: searchDate != null,

                          leading: const CircleAvatar(
                            backgroundColor: Color(0xFFFFE5E5),
                            child: Icon(
                              Icons.receipt_long,
                              color: Color(0xFFD5232C),
                            ),
                          ),

                          title: Text(
                            plan['order_date'] as String,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          subtitle: Text(
                            'Total: ${formatPrice(total)}\n'
                                '$quantity food items',
                          ),

                          children: [
                            const Divider(),

                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                children: [
                                  costRow('Target Cost', budget),
                                  costRow('Total Cost', total),

                                  costRow(
                                    'Remaining Budget',
                                    budget - total,
                                    color: Colors.green,
                                  ),
                                ],
                              ),
                            ),

                            const Divider(),

                            const Padding(
                              padding: EdgeInsets.all(8),
                              child: Text(
                                'Ordered Food Items',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),

                            ...items.map((item) {
                              final itemQuantity =
                              item['quantity'] as int;

                              final price = item['price'] as int;

                              return ListTile(
                                leading: const Icon(
                                  Icons.restaurant,
                                  color: Color(0xFFD5232C),
                                ),

                                title: Text(
                                  item['food_name'] as String,
                                ),

                                subtitle: Text(
                                  'Quantity: $itemQuantity',
                                ),

                                trailing: Text(
                                  formatPrice(price * itemQuantity),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              );
                            }),

                            const Divider(),

                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 12,
                                runSpacing: 8,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: busy
                                        ? null
                                        : () => editOrder(plan),
                                    icon: const Icon(Icons.edit),
                                    label: const Text('Edit Order'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.blue,
                                    ),
                                  ),

                                  ElevatedButton.icon(
                                    onPressed: busy
                                        ? null
                                        : () => deleteOrder(plan),
                                    icon: const Icon(Icons.delete),
                                    label: const Text('Delete Order'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor:
                                      const Color(0xFFD5232C),
                                      foregroundColor: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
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
}
