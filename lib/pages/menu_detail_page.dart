import 'package:flutter/material.dart';

/// Placeholder detail screen used by secondary dashboard menu entries.
/// It intentionally does not claim that the related feature is implemented.
class MenuDetailPage extends StatelessWidget {
  const MenuDetailPage({
    super.key,
    required this.title,
  });

  final String title;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF2F2F2),
        appBar: AppBar(
          backgroundColor: const Color(0xFF7A8A99),
          title: Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              letterSpacing: -1,
              height: 0.9,
              color: Colors.white,
            ),
          ),
        ),
        body: Center(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              letterSpacing: -1,
              height: 0.9,
            ),
          ),
        ),
      ),
    );
  }
}
