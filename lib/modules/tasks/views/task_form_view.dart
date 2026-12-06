import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../app/constants/app_colors.dart';
import '../../../app/constants/app_icons.dart';
import '../../../app/constants/app_strings.dart';
import '../../../data/models/task_model.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/custom_text_field.dart';
import '../controllers/task_controller.dart';

class TaskFormView extends GetView<TaskController> {
  const TaskFormView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(AppIcons.back, color: AppColors.textPrimary, size: 20),
          onPressed: () => Get.back(),
        ),
        title: Obx(
          () => Text(
            controller.isEditing.value ? AppStrings.editTask : AppStrings.newTask,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Form(
            key: controller.formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Title Field
                CustomTextField(
                  controller: controller.titleController,
                  label: AppStrings.title,
                  hintText: AppStrings.titleHint,
                  prefixIcon: AppIcons.title,
                  validator: controller.validateTitle,
                ),
                const SizedBox(height: 20),

                // Description Field
                CustomTextField(
                  controller: controller.descriptionController,
                  label: AppStrings.description,
                  hintText: AppStrings.descriptionHint,
                  prefixIcon: AppIcons.description,
                  maxLines: 4,
                ),
                const SizedBox(height: 20),

                // Due Date Selector
                const Text(
                  AppStrings.dueDate,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Obx(() {
                  final formattedDate =
                      DateFormat('EEE, MMM dd, yyyy').format(controller.selectedDueDate.value);
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: controller.selectedDueDate.value,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                        builder: (context, child) {
                          return Theme(
                            data: Theme.of(context).copyWith(
                              colorScheme: const ColorScheme.light(
                                primary: AppColors.primary,
                                onPrimary: Colors.white,
                                onSurface: AppColors.textPrimary,
                              ),
                            ),
                            child: child!,
                          );
                        },
                      );
                      if (picked != null) {
                        controller.setDueDate(picked);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.cardBorder, width: 1.2),
                      ),
                      child: Row(
                        children: [
                          const Icon(AppIcons.calendar, size: 20, color: AppColors.textSecondary),
                          const SizedBox(width: 12),
                          Text(
                            formattedDate,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const Spacer(),
                          const Icon(Icons.keyboard_arrow_down, color: AppColors.textSecondary),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 24),

                // Priority Selection
                const Text(
                  AppStrings.priority,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Obx(() {
                  return Row(
                    children: [
                      Expanded(
                        child: _buildPrioritySelector(
                          TaskPriority.low,
                          'Low',
                          AppColors.priorityLow,
                          AppColors.priorityLowBg,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildPrioritySelector(
                          TaskPriority.medium,
                          'Medium',
                          AppColors.priorityMedium,
                          AppColors.priorityMediumBg,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildPrioritySelector(
                          TaskPriority.high,
                          'High',
                          AppColors.priorityHigh,
                          AppColors.priorityHighBg,
                        ),
                      ),
                    ],
                  );
                }),
                const SizedBox(height: 36),

                // Save / Update Button
                Obx(
                  () => CustomButton(
                    text: controller.isEditing.value
                        ? AppStrings.updateTask
                        : AppStrings.saveTask,
                    isLoading: controller.isSaving.value,
                    onPressed: controller.isSaving.value
                        ? null
                        : () => controller.saveTask(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPrioritySelector(
    TaskPriority priority,
    String label,
    Color activeColor,
    Color activeBg,
  ) {
    final isSelected = controller.selectedPriority.value == priority;

    return GestureDetector(
      onTap: () => controller.setPriority(priority),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? activeBg : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? activeColor : AppColors.cardBorder,
            width: isSelected ? 2 : 1.2,
          ),
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: activeColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? activeColor : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
