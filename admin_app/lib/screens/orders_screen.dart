import 'package:flutter/material.dart';

enum DispatchStatus { pending, outForDelivery, delivered }

class CustomerOrder {
  final String id;
  final String customerName;
  final String phone;
  final String area;
  final List<String> itemsSummary;
  final int totalAmount;
  DispatchStatus status;

  CustomerOrder({
    required this.id,
    required this.customerName,
    required this.phone,
    required this.area,
    required this.itemsSummary,
    required this.totalAmount,
    this.status = DispatchStatus.pending,
  });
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
      itemsSummary: ['1x Basmati Rice (CTS)', '1x Milk Powder (CTS)'],
      totalAmount: 170000,
      status: DispatchStatus.pending,
    ),
    CustomerOrder(
      id: 'ORD-102',
      customerName: 'Joseph Mwamba',
      phone: '+255 754 000 102',
      area: 'Ukonga Mazizini',
      itemsSummary: ['2x Instant coffee (CTS)', '1x Brown sugar (CTS)'],
      totalAmount: 155000,
      status: DispatchStatus.outForDelivery,
    ),
  ];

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

  String _formatTzs(int amount) {
    final str = amount.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(str[i]);
    }
    return 'TZS ${buffer.toString()}';
  }

  void _cycleStatus(CustomerOrder order) {
    setState(() {
      if (order.status == DispatchStatus.pending) {
        order.status = DispatchStatus.outForDelivery;
      } else if (order.status == DispatchStatus.outForDelivery) {
        order.status = DispatchStatus.delivered;
      } else {
        order.status = DispatchStatus.pending;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Customer Orders & Dispatch')),
      body: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _orders.length,
        itemBuilder: (context, index) {
          final order = _orders[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${order.id} • ${order.customerName}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Chip(label: Text(_statusLabel(order.status))),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('Area: ${order.area}'),
                  Text('Phone: ${order.phone}'),
                  const SizedBox(height: 8),
                  ...order.itemsSummary.map((item) => Text('• $item')),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatTzs(order.totalAmount),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () => _cycleStatus(order),
                        child: const Text('Update Status'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
