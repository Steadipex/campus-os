import 'package:campus_os/features/attendance/attendance_calculator.dart';
import 'package:flutter/material.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});
  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final _form = GlobalKey<FormState>();
  final _attended = TextEditingController();
  final _held = TextEditingController();
  final _target = TextEditingController(text: '75');
  String? _result;

  @override
  void dispose() {
    _attended.dispose();
    _held.dispose();
    _target.dispose();
    super.dispose();
  }

  void _calculate() {
    final attended = int.tryParse(_attended.text);
    final held = int.tryParse(_held.text);
    final target = double.tryParse(_target.text);
    if (attended == null ||
        held == null ||
        target == null ||
        held <= 0 ||
        attended < 0 ||
        attended > held ||
        target <= 0 ||
        target >= 100) {
      setState(
        () => _result =
            'Enter valid values: attended cannot exceed classes held, and target must be between 0 and 100.',
      );
      return;
    }
    final needed = classesNeeded(
      attended: attended,
      held: held,
      targetPercent: target,
    );
    setState(
      () => _result =
          'Current attendance: ${(100 * attended / held).toStringAsFixed(1)}%\nAttend $needed more consecutive classes to reach your target.',
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Attendance calculator')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Enter your own figures. This calculator does not connect to VTOP.',
          ),
          const SizedBox(height: 20),
          TextFormField(
            controller: _attended,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Classes attended'),
          ),
          TextFormField(
            controller: _held,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Classes held'),
          ),
          TextFormField(
            controller: _target,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Target percentage'),
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: _calculate, child: const Text('Calculate')),
          if (_result != null)
            Padding(
              padding: const EdgeInsets.only(top: 20),
              child: Text(_result!),
            ),
        ],
      ),
    ),
  );
}
