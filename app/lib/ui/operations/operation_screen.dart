import 'package:app/app/operation_repo.dart';
import 'package:app/app/app_dependencies.dart';
import 'package:app/app/vehicle_service.dart';
import 'package:app/ui/delete_and_refresh.dart';
import 'package:app/ui/list_state_view.dart';
import 'package:app/ui/list_view_model.dart';
import 'package:app/ui/operations/operation_card.dart';
import 'package:app/ui/operations/operation_form_screen.dart';
import 'package:app/ui/operations/service_info_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/model.dart';

class const OperationScreen({super.key, required final VehicleService vehicleService})
    extends StatefulWidget {
  static const vehicleNameTextKey = ValueKey('operations-vehicle-name');
  static const loadingIndicatorKey = ValueKey('operations-loading-indicator');
  static const errorTextKey = ValueKey('operations-error-text');
  static const emptyTextKey = ValueKey('operations-empty-text');
  static const retryButtonKey = ValueKey('operations-retry-button');
  static const deleteErrorSnackBarKey = ValueKey('operation-delete-error-snackbar');
  static const addButtonKey = ValueKey('operations-add-button');

  static ValueKey<String> operationKey(String id) => ValueKey('operation-$id');

  @override
  State<OperationScreen> createState() => _OperationScreenState();
}

class _OperationScreenState extends State<OperationScreen> {
  late final OperationRepo _repo;
  late final ListViewModel<Operation> _model;

  @override
  void initState() {
    super.initState();
    _repo = AppDependencies.read(context).operationRepo;
    _model = ListViewModel<Operation>(fetch: () => _repo.list(widget.vehicleService.service.id));
    _model.load();
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.build_outlined, size: 30),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .start,
                children: [
                  Text(
                    widget.vehicleService.vehicle.name,
                    key: OperationScreen.vehicleNameTextKey,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  ServiceInfoText(
                    service: widget.vehicleService.service,
                    mileageUnit: widget.vehicleService.vehicle.mileageUnit,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: ListStateView<Operation>(
        model: _model,
        loadingIndicatorKey: OperationScreen.loadingIndicatorKey,
        errorTextKey: OperationScreen.errorTextKey,
        retryButtonKey: OperationScreen.retryButtonKey,
        emptyTextKey: OperationScreen.emptyTextKey,
        errorMessage: 'Error loading operations',
        emptyMessage: 'No operations yet',
        itemBuilder: _buildOperationCard,
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: OperationScreen.addButtonKey,
        icon: const Icon(Icons.add),
        label: const Text('New Operation'),
        onPressed: () => _openOperationForm(),
      ),
    );
  }

  OperationCard _buildOperationCard(Operation operation) => OperationCard(
    key: OperationScreen.operationKey(operation.id),
    operation: operation,
    onAction: (action) {
      switch (action) {
        case OperationAction.edit:
          _openOperationForm(operation: operation);
        case OperationAction.delete:
          _deleteOperation(operation);
      }
    },
  );

  Future<void> _deleteOperation(Operation operation) => confirmDeleteAndRefresh(
    context: context,
    title: 'Delete operation?',
    message: 'Delete "${operation.name}"? This cannot be undone.',
    delete: () => _repo.delete(operation.id),
    refresh: _model.load,
    errorSnackBarKey: OperationScreen.deleteErrorSnackBarKey,
  );

  Future<void> _openOperationForm({Operation? operation}) async {
    final refresh = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => OperationFormScreen(
          vehicleService: widget.vehicleService,
          operation: operation,
          onCreateConflict: _model.load,
        ),
      ),
    );
    if (refresh == true && mounted) await _model.load();
  }
}
