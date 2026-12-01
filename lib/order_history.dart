
import 'package:flutter/material.dart';
import 'database/database_helper.dart';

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

  @override
  void initState() {
    super.initState();
    orders = DatabaseHelper.instance.getOrderPlans();
  }

  // Converts prices from cents to dollars.
  String formatPrice(int price) {
    return '\$${(price / 100).toStringAsFixed(2)}';
  }

  // Converts a date into the database date format.
  String formatDate(DateTime date) {
    return '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  // Allows the user to search for an order by date.
  Future<void> searchByDate() async {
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

  // Removes the date filter and displays all orders.
  void showAllOrders() {
    setState(() {
      searchDate = null;
      orders = DatabaseHelper.instance.getOrderPlans();
    });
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
                  onPressed: searchByDate,
                  icon: const Icon(Icons.calendar_month),
                  label: const Text('Search by Date'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                    const Color(0xFFD5232C),
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ),

            TextButton(
              onPressed: showAllOrders,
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

                      final items = List<Map<String, dynamic>>
                          .from(plan['items'] as List);

                      final budget =
                      plan['target_cost'] as int;

                      final total =
                      plan['total_cost'] as int;

                      return Card(
                        color: Colors.white,
                        margin: const EdgeInsets.only(
                          bottom: 12,
                        ),
                        child: ExpansionTile(
                          key: ValueKey(
                            '${plan['id']}-${searchDate != null}',
                          ),
                          initiallyExpanded:
                          searchDate != null,
                          leading: const CircleAvatar(
                            backgroundColor:
                            Color(0xFFFFE5E5),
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
                                '${items.length} food items',
                          ),

                          children: [
                            const Divider(),

                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                    MainAxisAlignment
                                        .spaceBetween,
                                    children: [
                                      const Text('Target Cost'),
                                      Text(formatPrice(budget)),
                                    ],
                                  ),

                                  const SizedBox(height: 8),

                                  Row(
                                    mainAxisAlignment:
                                    MainAxisAlignment
                                        .spaceBetween,
                                    children: [
                                      const Text('Total Cost'),
                                      Text(formatPrice(total)),
                                    ],
                                  ),

                                  const SizedBox(height: 8),

                                  Row(
                                    mainAxisAlignment:
                                    MainAxisAlignment
                                        .spaceBetween,
                                    children: [
                                      const Text(
                                        'Remaining Budget',
                                      ),
                                      Text(
                                        formatPrice(
                                          budget - total,
                                        ),
                                        style: const TextStyle(
                                          color: Colors.green,
                                          fontWeight:
                                          FontWeight.bold,
                                        ),
                                      ),
                                    ],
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
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ),

                            ...items.map((item) {
                              final quantity =
                              item['quantity'] as int;

                              final price =
                              item['price'] as int;

                              return ListTile(
                                leading: const Icon(
                                  Icons.restaurant,
                                  color: Color(0xFFD5232C),
                                ),
                                title: Text(
                                  item['food_name'] as String,
                                ),
                                subtitle: Text(
                                  'Quantity: $quantity',
                                ),
                                trailing: Text(
                                  formatPrice(price * quantity),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              );
                            }),

                            const SizedBox(height: 8),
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
