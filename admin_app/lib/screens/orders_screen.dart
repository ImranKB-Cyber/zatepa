import 'package:flutter/material.dart';

import '../models/product.dart';

enum DispatchStatus { pending, outForDelivery, delivered }

class OrderLine {
  final Product product;
  final int quantity;

  const OrderLine({required this.product, required this.quantity});

  int get subtotal => product.price * quantity;
}

class CustomerOrder {
  final String id;
  final String customerName;
  final String phone;
  final String area;
  final List<OrderLine> items;
  final DispatchStatus status;

  const CustomerOrder({
    required this.id,
    required this.customerName,
    required this.phone,
    required this.area,
    required this.items,
    this.status = DispatchStatus.pending,
  });

  int get totalAmount =>
      items.fold(0, (total, item) => total + item.subtotal);

  CustomerOrder copyWith({
    String? customerName,
    String? phone,
    String? area,
    List<OrderLine>? items,
    DispatchStatus? status,
  }) {
    return CustomerOrder(
      id: id,
      customerName: customerName ?? this.customerName,
      phone: phone ?? this.phone,
      area: area ?? this.area,
      items: items ?? this.items,
      status: status ?? this.status,
    );
  }
}

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final List<CustomerOrder> _orders = [
    CustomerOrder(
      id: 'ORD-101',
      customerName: 'Amina Hassan',
      phone: '+255 712 000 101',
      area: 'Ukonga Banana - near main stage',
      items: [
        OrderLine(product: productCatalog[0], quantity: 1),
        OrderLine(product: productCatalog[1], quantity: 1),
      ],
    ),
    CustomerOrder(
      id: 'ORD-102',
      customerName: 'Joseph Mwamba',
      phone: '+255 754 000 102',
      area: 'Ukonga Mazizini',
      items: [
        OrderLine(product: productCatalog[2], quantity: 2),
        OrderLine(product: productCatalog[3], quantity: 1),
      ],
      status: DispatchStatus.outForDelivery,
    ),
  ];

  Future<void> _createOrder() async {
    final order = await showDialog<CustomerOrder>(
      context: context,
      builder: (_) => _OrderFormDialog(
        order: CustomerOrder(
          id: 'ORD-${101 + _orders.length}',
          customerName: '',
          phone: '',
          area: '',
          items: const [],
        ),
      ),
    );
    if (order == null || !mounted) return;
    setState(() => _orders.insert(0, order));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Order created')),
    );
  }

  void _saveOrder(CustomerOrder updatedOrder) {
    final index = _orders.indexWhere((order) => order.id == updatedOrder.id);
    if (index >= 0) setState(() => _orders[index] = updatedOrder);
  }

  void _openOrder(CustomerOrder order) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrderOverviewScreen(
          order: order,
          onSave: _saveOrder,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Customer Orders & Dispatch')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createOrder,
        icon: const Icon(Icons.add),
        label: const Text('Create order'),
      ),
      body: _orders.isEmpty
          ? const Center(child: Text('No orders yet'))
          : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: _orders.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final order = _orders[index];
                return Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    title: Text(
                      '${order.id} • ${order.customerName}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '${order.area}\n${order.items.length} items • ${formatTzs(order.totalAmount)}',
                      ),
                    ),
                    isThreeLine: true,
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _StatusChip(status: order.status),
                        Icon(
                          Icons.chevron_right,
                          color: Colors.grey.shade600,
                          size: 20,
                        ),
                      ],
                    ),
                    onTap: () => _openOrder(order),
                  ),
                );
              },
            ),
    );
  }
}

class OrderOverviewScreen extends StatefulWidget {
  final CustomerOrder order;
  final ValueChanged<CustomerOrder> onSave;

  const OrderOverviewScreen({
    super.key,
    required this.order,
    required this.onSave,
  });

  @override
  State<OrderOverviewScreen> createState() => _OrderOverviewScreenState();
}

class _OrderOverviewScreenState extends State<OrderOverviewScreen> {
  late CustomerOrder _order = widget.order;

  Future<void> _editOrder() async {
    final updatedOrder = await showDialog<CustomerOrder>(
      context: context,
      builder: (_) => _OrderFormDialog(order: _order),
    );
    if (updatedOrder == null || !mounted) return;
    widget.onSave(updatedOrder);
    setState(() => _order = updatedOrder);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Order updated')),
    );
  }

  void _updateStatus() {
    final nextStatus = switch (_order.status) {
      DispatchStatus.pending => DispatchStatus.outForDelivery,
      DispatchStatus.outForDelivery => DispatchStatus.delivered,
      DispatchStatus.delivered => DispatchStatus.pending,
    };
    final updatedOrder = _order.copyWith(status: nextStatus);
    widget.onSave(updatedOrder);
    setState(() => _order = updatedOrder);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F7),
      appBar: AppBar(
        title: Text(_order.id),
        actions: [
          IconButton(
            tooltip: 'Edit order',
            onPressed: _editOrder,
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          _order.customerName,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      _StatusChip(status: _order.status),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _InfoRow(icon: Icons.phone_outlined, text: _order.phone),
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: Icons.location_on_outlined,
                    text: _order.area,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Items',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  for (final item in _order.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${item.quantity} × ${item.product.name}',
                            ),
                          ),
                          Text(formatTzs(item.subtotal)),
                        ],
                      ),
                    ),
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        formatTzs(_order.totalAmount),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _updateStatus,
            icon: const Icon(Icons.local_shipping_outlined),
            label: Text('Update status: ${_statusLabel(_order.status)}'),
          ),
        ],
      ),
    );
  }
}

class _OrderFormDialog extends StatefulWidget {
  final CustomerOrder order;

  const _OrderFormDialog({required this.order});

  @override
  State<_OrderFormDialog> createState() => _OrderFormDialogState();
}

class _OrderFormDialogState extends State<_OrderFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController =
      TextEditingController(text: widget.order.customerName);
  late final _phoneController = TextEditingController(text: widget.order.phone);
  late final _areaController = TextEditingController(text: widget.order.area);
  late final Map<String, int> _quantities = {
    for (final line in widget.order.items)
      line.product.name: line.quantity,
  };
  late DispatchStatus _status = widget.order.status;
  bool _itemsError = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _areaController.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required' : null;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.order.customerName.isEmpty ? 'Create order' : 'Edit order',
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Customer name'),
                  validator: _required,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone'),
                  validator: _required,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _areaController,
                  decoration:
                      const InputDecoration(labelText: 'Delivery area/address'),
                  validator: _required,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<DispatchStatus>(
                  value: _status,
                  decoration: const InputDecoration(labelText: 'Order status'),
                  items: DispatchStatus.values
                      .map(
                        (status) => DropdownMenuItem(
                          value: status,
                          child: Text(_statusLabel(status)),
                        ),
                      )
                      .toList(),
                  onChanged: (status) {
                    if (status != null) setState(() => _status = status);
                  },
                ),
                const SizedBox(height: 16),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Products',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                for (final product in productCatalog)
                  _ProductQuantityRow(
                    product: product,
                    quantity: _quantities[product.name] ?? 0,
                    onChanged: (quantity) => setState(() {
                      if (quantity == 0) {
                        _quantities.remove(product.name);
                      } else {
                        _quantities[product.name] = quantity;
                      }
                      _itemsError = false;
                    }),
                  ),
                if (_itemsError)
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Add at least one product',
                      style: TextStyle(color: Colors.red),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            if (_quantities.isEmpty) {
              setState(() => _itemsError = true);
              return;
            }
            Navigator.pop(
              context,
              CustomerOrder(
                id: widget.order.id,
                customerName: _nameController.text.trim(),
                phone: _phoneController.text.trim(),
                area: _areaController.text.trim(),
                status: _status,
                items: [
                  for (final product in productCatalog)
                    if ((_quantities[product.name] ?? 0) > 0)
                      OrderLine(
                        product: product,
                        quantity: _quantities[product.name]!,
                      ),
                ],
              ),
            );
          },
          child: const Text('Save order'),
        ),
      ],
    );
  }
}

class _ProductQuantityRow extends StatelessWidget {
  final Product product;
  final int quantity;
  final ValueChanged<int> onChanged;

  const _ProductQuantityRow({
    required this.product,
    required this.quantity,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final availableToAdd = product.inStock;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(product.name),
      subtitle: Text(
        '${formatTzs(product.price)}${product.inStock ? '' : ' • Out of stock'}',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Remove one ${product.name}',
            onPressed: quantity == 0 ? null : () => onChanged(quantity - 1),
            icon: const Icon(Icons.remove_circle_outline),
          ),
          Text('$quantity'),
          IconButton(
            tooltip: 'Add one ${product.name}',
            onPressed:
                availableToAdd ? () => onChanged(quantity + 1) : null,
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final DispatchStatus status;

  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      DispatchStatus.pending => Colors.orange.shade800,
      DispatchStatus.outForDelivery => Colors.blue.shade700,
      DispatchStatus.delivered => Colors.green.shade700,
    };
    return Chip(
      label: Text(_statusLabel(status)),
      labelStyle: TextStyle(color: color, fontSize: 12),
      backgroundColor: color.withValues(alpha: 0.1),
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Colors.grey.shade700),
        const SizedBox(width: 8),
        Expanded(child: Text(text)),
      ],
    );
  }
}

String _statusLabel(DispatchStatus status) {
  switch (status) {
    case DispatchStatus.pending:
      return 'Pending';
    case DispatchStatus.outForDelivery:
      return 'Out for Delivery';
    case DispatchStatus.delivered:
      return 'Delivered';
  }
}
