import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class AddPortionBottomSheet extends StatefulWidget {
  const AddPortionBottomSheet({super.key});

  @override
  State<AddPortionBottomSheet> createState() => _AddPortionBottomSheetState();
}

class _AddPortionBottomSheetState extends State<AddPortionBottomSheet> {
  final TextEditingController portionController = TextEditingController();
  final TextEditingController tenantController = TextEditingController();
  String status = 'Pending';

  @override
  void dispose() {
    portionController.dispose();
    tenantController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Add Portion',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Configure a unit or portion in this property',
              style: TextStyle(fontSize: 13, color: AppColors.textMuted),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: portionController,
              decoration: const InputDecoration(
                labelText: 'Portion Name',
                hintText: 'e.g. Upper Portion',
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: tenantController,
              decoration: const InputDecoration(
                labelText: 'Tenant Name',
                hintText: 'Optional initial resident',
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: status,
              items: const [
                DropdownMenuItem(value: 'Paid', child: Text('Paid')),
                DropdownMenuItem(value: 'Pending', child: Text('Pending')),
              ],
              onChanged: (value) => setState(() => status = value!),
              decoration: const InputDecoration(labelText: 'Status'),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Save Portion'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
