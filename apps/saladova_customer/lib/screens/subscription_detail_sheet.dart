import 'package:flutter/material.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_design_system/saladova_design_system.dart';
import '../services/customer_session_service.dart';

class SubscriptionDetailSheet extends StatefulWidget {
  final String subscriptionId;
  final VoidCallback? onSubscriptionUpdated;
  final SaladovaApiClient? apiClient;

  const SubscriptionDetailSheet({
    super.key,
    required this.subscriptionId,
    this.onSubscriptionUpdated,
    this.apiClient,
  });

  @override
  State<SubscriptionDetailSheet> createState() => _SubscriptionDetailSheetState();
}

class _SubscriptionDetailSheetState extends State<SubscriptionDetailSheet> {
  late final SaladovaApiClient _apiClient;

  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic>? _subscription;
  List<dynamic> _deliveries = [];

  final List<Map<String, dynamic>> _swapOptions = [
    {
      'sku': 'SALAD-AVOCADO-CRUNCH',
      'name': 'Avocado Zest & Quinoa Crunch',
      'calories': 395,
      'protein': 26.0,
      'dressing': 'Spices Roots Prebiotic Vinaigrette',
    },
    {
      'sku': 'SALAD-PANEER-PROTEIN',
      'name': 'Herb Grilled Paneer Protein Feast',
      'calories': 440,
      'protein': 29.5,
      'dressing': 'Cold-Pressed Herb Lime Dressing',
    },
    {
      'sku': 'BOWL-SMOKED-TOFU-TERIYAKI',
      'name': 'Smoked Tofu Teriyaki Warm Bowl',
      'calories': 465,
      'protein': 28.0,
      'dressing': 'Spices Roots Low-GI Teriyaki Glaze',
    },
    {
      'sku': 'MEAL-MEDITERRANEAN-HARVEST',
      'name': 'Chef Mediterranean Harvest Plate',
      'calories': 480,
      'protein': 34.0,
      'dressing': 'Cold-Pressed Herb Emulsion',
    },
  ];

  @override
  void initState() {
    super.initState();
    _apiClient = widget.apiClient ?? CustomerSessionManager.instance.apiClient;
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    if (widget.subscriptionId.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'No subscription selected.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await _apiClient.getSubscriptionSchedule(widget.subscriptionId);
      if (!mounted) return;
      final data = res['data'];
      if (data is Map<String, dynamic>) {
        setState(() {
          _subscription = data;
          _deliveries = (data['deliveries'] as List<dynamic>?) ?? [];
          _isLoading = false;
        });
        return;
      }
      setState(() {
        _isLoading = false;
        _errorMessage = 'Subscription details were unavailable.';
      });
    } on SaladovaApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load subscription schedule. Please try again.';
      });
    }
  }

  Future<void> _swapMeal(String dateStr, Map<String, dynamic> newMeal) async {
    try {
      final res = await _apiClient.mutateSubscriptionDelivery(
        widget.subscriptionId,
        dateStr,
        'SWAP_MEAL',
        newMealSnapshot: newMeal,
      );
      if (!mounted) return;
      if (res['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Meal for $dateStr updated to ${newMeal['name']}!')),
        );
        _loadDetails();
        widget.onSubscriptionUpdated?.call();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not swap meal: $e')),
      );
    }
  }

  Future<void> _skipDelivery(String dateStr) async {
    try {
      final res = await _apiClient.skipSubscriptionDelivery(widget.subscriptionId, dateStr);
      if (!mounted) return;
      if (res['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delivery for $dateStr skipped. Entitlement preserved.')),
        );
        _loadDetails();
        widget.onSubscriptionUpdated?.call();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not skip delivery: $e')),
      );
    }
  }

  Future<void> _pauseSubscription() async {
    final start = DateTime.now().add(const Duration(days: 1));
    final end = start.add(const Duration(days: 4));
    try {
      final res = await _apiClient.pauseSubscription(
        widget.subscriptionId,
        start.toIso8601String().split('T')[0],
        end.toIso8601String().split('T')[0],
        reason: 'Customer initiated pause',
      );
      if (!mounted) return;
      if (res['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message'] ?? 'Subscription paused.')),
        );
        _loadDetails();
        widget.onSubscriptionUpdated?.call();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not pause: $e')),
      );
    }
  }

  Future<void> _resumeSubscription() async {
    try {
      final res = await _apiClient.resumeSubscription(widget.subscriptionId);
      if (!mounted) return;
      if (res['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Subscription resumed successfully! Upcoming deliveries active.')),
        );
        _loadDetails();
        widget.onSubscriptionUpdated?.call();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not resume: $e')),
      );
    }
  }

  Future<void> _renewSubscription() async {
    try {
      final res = await _apiClient.renewSubscription(widget.subscriptionId, paymentMethod: 'UPI');
      if (!mounted) return;
      if (res['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message'] ?? 'Subscription renewed successfully!')),
        );
        _loadDetails();
        widget.onSubscriptionUpdated?.call();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not renew: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.pureWhite, // PURE WHITE BACKGROUND
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusXl)),
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.94,
      ),
      child: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.digitalLavender))
          : _errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cloud_off_rounded, size: 36, color: AppColors.error),
                        const SizedBox(height: 12),
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13.5,
                            color: AppColors.darkCharcoal,
                          ),
                        ),
                        const SizedBox(height: 16),
                        SaladovaPrimaryButton(
                          label: 'Retry',
                          icon: Icons.refresh_rounded,
                          onPressed: _loadDetails,
                        ),
                      ],
                    ),
                  ),
                )
              : _subscription == null
                  ? const Center(child: Text('Subscription not found.'))
                  : _buildContent(),
    );
  }

  Widget _buildContent() {
    final plan = _subscription!['plan'] as Map<String, dynamic>?;
    final status = _subscription!['status'] as String? ?? 'ACTIVE';
    final isPaused = status == 'PAUSED';
    final isPending = status == 'PENDING_PAYMENT';
    final subNum = _subscription!['subscriptionNumber'] ?? '';
    final goal = _subscription!['wellnessGoal'] ?? 'EVERYDAY_WELLNESS';
    final durationModel = _subscription!['durationModel'] ?? 'CALENDAR_DAYS';
    final totalEntitlement = _subscription!['totalEntitlement'] ?? 0;
    final expiryDate = (_subscription!['expiryDate'] as String?)?.split('T')[0] ?? '';

    return Column(
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space6, vertical: AppSpacing.space4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SaladovaNutritionBadge(text: isPending ? 'PENDING PAYMENT' : (isPaused ? 'PAUSED' : 'ACTIVE')),
                      const SizedBox(width: 8),
                      SaladovaLavenderBadge(text: durationModel),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(plan?['name'] ?? 'Meal Subscription', style: AppTypography.heading2),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close, color: AppColors.darkCharcoal),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        const Divider(color: AppColors.borderSubtle, height: 1),

        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.space6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Info Summary Card
                Container(
                  padding: const EdgeInsets.all(AppSpacing.space4),
                  decoration: BoxDecoration(
                    color: AppColors.pureWhite,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(color: AppColors.borderSubtle),
                    boxShadow: AppShadows.sm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Subscription #$subNum', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.digitalLavender)),
                          Text('Expiry: $expiryDate', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('Nutritional Goal: $goal • $totalEntitlement Total Deliveries', style: const TextStyle(fontSize: 12)),
                      const SizedBox(height: 4),
                      const Text('Dispatch: SALADOVA Launch Cloud Kitchen (Horamavu, Bengaluru)', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.space5),

                // Lifecycle Actions (Pause, Resume, Renew)
                Row(
                  children: [
                    if (!isPaused)
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.pause_circle_outline, size: 18, color: AppColors.darkCharcoal),
                          label: const Text('Pause (4 Days)', style: TextStyle(color: AppColors.darkCharcoal, fontSize: 12)),
                          onPressed: _pauseSubscription,
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.borderSubtle),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      )
                    else
                      Expanded(
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.play_circle_fill, size: 18, color: AppColors.pureWhite),
                          label: const Text('Resume Plan', style: TextStyle(fontSize: 12)),
                          onPressed: _resumeSubscription,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.digitalLavender,
                            foregroundColor: AppColors.pureWhite,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                    const SizedBox(width: AppSpacing.space3),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.autorenew, size: 18, color: AppColors.coral),
                        label: const Text('Renew Plan', style: TextStyle(color: AppColors.coral, fontSize: 12, fontWeight: FontWeight.bold)),
                        onPressed: _renewSubscription,
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppColors.coral),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: AppSpacing.space6),

                // Deliveries Calendar List
                const Text('Scheduled Delivery Calendar', style: AppTypography.heading3),
                const SizedBox(height: 2),
                const Text('Manage individual delivery dates before slot cutoffs:', style: AppTypography.bodySmall),
                const SizedBox(height: AppSpacing.space4),

                if (_deliveries.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Text('No deliveries scheduled yet.', style: AppTypography.bodySmall),
                    ),
                  )
                else
                  ..._deliveries.map((d) {
                    final dateStr = (d['deliveryDate'] as String?)?.split('T')[0] ?? '';
                    final dStatus = d['status'] as String? ?? 'SCHEDULED';
                    final meal = (d['mealSnapshot'] as Map<String, dynamic>?) ?? {};
                    final isDeliveryPaused = dStatus == 'PAUSED';
                    final isDeliverySkipped = dStatus == 'SKIPPED';

                    return Container(
                      margin: const EdgeInsets.only(bottom: AppSpacing.space3),
                      padding: const EdgeInsets.all(AppSpacing.space4),
                      decoration: BoxDecoration(
                        color: AppColors.pureWhite,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        border: Border.all(
                          color: isDeliveryPaused
                              ? AppColors.textMuted.withValues(alpha: 0.3)
                              : isDeliverySkipped
                                  ? AppColors.coral.withValues(alpha: 0.3)
                                  : AppColors.borderSubtle,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 60,
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            decoration: BoxDecoration(
                              color: isDeliverySkipped
                                  ? AppColors.coral.withValues(alpha: 0.15)
                                  : isDeliveryPaused
                                      ? AppColors.lavenderLight.withValues(alpha: 0.2)
                                      : AppColors.electricLime.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              dStatus,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                color: isDeliverySkipped ? AppColors.coral : AppColors.darkCharcoal,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.space3),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(dateStr, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                Text(
                                  meal['name']?.toString() ?? 'Gourmet Salad',
                                  style: const TextStyle(fontSize: 12, color: AppColors.darkCharcoal),
                                ),
                                if (meal['calories'] != null)
                                  Text(
                                    '${meal['calories']} kcal • Cutoff: 8:00 PM previous day',
                                    style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                                  ),
                              ],
                            ),
                          ),
                          if (!isDeliverySkipped && !isDeliveryPaused) ...[
                            PopupMenuButton<Map<String, dynamic>>(
                              tooltip: 'Swap Meal',
                              child: const Padding(
                                padding: EdgeInsets.all(6),
                                child: Text('Swap', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.digitalLavender)),
                              ),
                              onSelected: (newM) => _swapMeal(dateStr, newM),
                              itemBuilder: (ctx) => _swapOptions.map((opt) {
                                return PopupMenuItem(
                                  value: opt,
                                  child: Text(opt['name'].toString(), style: const TextStyle(fontSize: 12)),
                                );
                              }).toList(),
                            ),
                            IconButton(
                              icon: const Icon(Icons.skip_next_rounded, size: 20, color: AppColors.coral),
                              tooltip: 'Skip this delivery',
                              onPressed: () => _skipDelivery(dateStr),
                            ),
                          ],
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
