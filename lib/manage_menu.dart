
import 'package:flutter/material.dart';
import 'database/database_helper.dart';

class ManageMenuScreen extends StatefulWidget {
  const ManageMenuScreen({super.key});

  @override
  State<ManageMenuScreen> createState() =>
      _ManageMenuScreenState();
}

class _ManageMenuScreenState extends State<ManageMenuScreen> {
  late Future<List<Map<String, dynamic>>> foodItems;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    foodItems = DatabaseHelper.instance.getFoodItems();
  }

  String formatPrice(int price) {
    return '\$${(price / 100).toStringAsFixed(2)}';
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // Refreshes the menu after a database operation.
  void refreshMenu() {
    setState(() {
      foodItems = DatabaseHelper.instance.getFoodItems();
    });
  }

  // Opens the form for adding or updating a food item.
  Future<void> openFoodForm({
    Map<String, dynamic>? item,
  }) async {
    if (busy) return;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => FoodItemDialog(item: item),
    );

    if (!mounted || result == null) return;

    setState(() => busy = true);

    try {
      if (item == null) {
        await DatabaseHelper.instance.addFoodItem(
          name: result['name'] as String,
          price: result['price'] as int,
          category: result['category'] as String,
        );
      } else {
        await DatabaseHelper.instance.updateFoodItem(
          id: item['id'] as int,
          name: result['name'] as String,
          price: result['price'] as int,
          category: result['category'] as String,
        );
      }

      if (!mounted) return;

      refreshMenu();

      showMessage(
        item == null
            ? 'Food item added successfully!'
            : 'Food item updated successfully!',
      );
    } catch (e) {
      if (mounted) showMessage('Operation failed: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  // Requests confirmation before deleting a food item.
  Future<void> deleteFood(Map<String, dynamic> item) async {
    if (busy) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Food Item'),
        content: Text(
          'Are you sure you want to delete ${item['name']}?',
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
      await DatabaseHelper.instance.deleteFoodItem(
        item['id'] as int,
      );

      if (!mounted) return;

      refreshMenu();
      showMessage('Food item deleted successfully!');
    } catch (e) {
      if (mounted) showMessage('Delete failed: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text(
          'Manage Menu',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: busy ? null : () => openFoodForm(),
        backgroundColor: const Color(0xFFD5232C),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add Food Item'),
      ),

      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 12),

            Image.asset(
              'assets/poulet_rouge_logo.png',
              height: 65,
              width: 120,
              fit: BoxFit.contain,
            ),

            const Text(
              'Manage Food Items',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Color(0xFFD5232C),
              ),
            ),

            const SizedBox(height: 8),

            const Text('Add, update or remove menu items.'),

            if (busy) const LinearProgressIndicator(),

            const SizedBox(height: 12),

            Expanded(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: foodItems,
                builder: (context, snapshot) {
                  if (snapshot.connectionState ==
                      ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(),
                    );
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Text('Error: ${snapshot.error}'),
                    );
                  }

                  final items = snapshot.data ?? [];

                  if (items.isEmpty) {
                    return const Center(
                      child: Text('No food items available.'),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(
                      12, 8, 12, 90,
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];

                      return Card(
                        color: Colors.white,
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: Color(0xFFFFE5E5),
                            child: Icon(
                              Icons.restaurant,
                              color: Color(0xFFD5232C),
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

                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Edit Food Item',
                                icon: const Icon(
                                  Icons.edit,
                                  color: Colors.blue,
                                ),
                                onPressed: busy
                                    ? null
                                    : () => openFoodForm(
                                  item: item,
                                ),
                              ),

                              IconButton(
                                tooltip: 'Delete Food Item',
                                icon: const Icon(
                                  Icons.delete,
                                  color: Colors.red,
                                ),
                                onPressed: busy
                                    ? null
                                    : () => deleteFood(item),
                              ),
                            ],
                          ),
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

class FoodItemDialog extends StatefulWidget {
  final Map<String, dynamic>? item;

  const FoodItemDialog({super.key, this.item});

  @override
  State<FoodItemDialog> createState() =>
      _FoodItemDialogState();
}

class _FoodItemDialogState extends State<FoodItemDialog> {
  final formKey = GlobalKey<FormState>();

  late TextEditingController nameController;
  late TextEditingController priceController;
  late TextEditingController categoryController;

  @override
  void initState() {
    super.initState();

    final item = widget.item;

    nameController = TextEditingController(
      text: item == null ? '' : item['name'] as String,
    );

    priceController = TextEditingController(
      text: item == null
          ? ''
          : ((item['price'] as int) / 100)
          .toStringAsFixed(2),
    );

    categoryController = TextEditingController(
      text: item == null ? '' : item['category'] as String,
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    priceController.dispose();
    categoryController.dispose();
    super.dispose();
  }

  // Validates the form and converts the price to cents.
  void submitForm() {
    if (!formKey.currentState!.validate()) return;

    final parts = priceController.text.trim().split('.');

    final price = int.parse(parts[0]) * 100 +
        (parts.length == 2
            ? int.parse(parts[1].padRight(2, '0'))
            : 0);

    Navigator.pop(context, {
      'name': nameController.text.trim(),
      'price': price,
      'category': categoryController.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.item == null
            ? 'Add Food Item'
            : 'Edit Food Item',
      ),

      content: SingleChildScrollView(
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Food Name',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter a food name.';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 12),

              TextFormField(
                controller: priceController,
                keyboardType:
                const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Price',
                  prefixText: '\$',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null ||
                      !RegExp(r'^\d{1,6}(\.\d{1,2})?$')
                          .hasMatch(value.trim())) {
                    return 'Enter a valid price.';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 12),

              TextFormField(
                controller: categoryController,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  hintText: 'Bowls, Sides, Drinks...',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter a category.';
                  }

                  return null;
                },
              ),
            ],
          ),
        ),
      ),

      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),

        ElevatedButton(
          onPressed: submitForm,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFD5232C),
            foregroundColor: Colors.white,
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
