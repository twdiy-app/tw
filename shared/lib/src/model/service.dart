import 'operation.dart';

class const Service(
  final String id, {
  required final String vehicleId,
  required final DateTime date,
  required final int odometer,
  required final String details,
  final List<Operation> operations = const [],
});
