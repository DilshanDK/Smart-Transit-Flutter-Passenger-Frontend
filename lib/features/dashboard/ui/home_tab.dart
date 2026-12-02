// ignore_for_file: unused_import, deprecated_member_use
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_event.dart';
import '../../auth/bloc/auth_state.dart';
import '../../wallet/bloc/wallet_bloc.dart';
import '../../wallet/bloc/wallet_event.dart';
import '../../wallet/bloc/wallet_state.dart';
import '../../wallet/data/repositories/wallet_repository.dart';
import '../../journey/ui/journey_detail_screen.dart';
import '../../ticket/ui/qr_ticket_screen.dart';
import '../../tracking/ui/tracking_screen.dart';

class HomeTab extends StatefulWidget {
  final VoidCallback onWalletTap;
  final VoidCallback onTrackTap;

  const HomeTab({
    super.key,
    required this.onWalletTap,
    required this.onTrackTap,
  });

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  List<Map<String, dynamic>> _journeys = [];
  bool _isLoadingJourneys = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadJourneys();
    });
  }

  Future<void> _loadJourneys() async {
    try {
      final repo = RepositoryProvider.of<WalletRepository>(context);
      final list = await repo.getPassengerJourneys();
      if (!mounted) return;
      setState(() {
        _journeys = list;
        _isLoadingJourneys = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingJourneys = false;
      });
    }
  }

  String _formatJourneyDate(dynamic rawTimestamp) {
    final parsed = rawTimestamp is String ? DateTime.tryParse(rawTimestamp) : null;
    if (parsed == null) return 'Recent';
    final local = parsed.toLocal();
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';
    return '${months[local.month - 1]} ${local.day}, $hour12:$minute $period';
  }

  double _parseJourneyFare(dynamic rawFare) {
    if (rawFare is num) return rawFare.toDouble();
    if (rawFare is String) return double.tryParse(rawFare) ?? 0.0;
    return 0.0;
  }

  void _openAllJourneysSheet(BuildContext context, bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1A1F26) : Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          maxChildSize: 0.9,
          minChildSize: 0.4,
          expand: false,
          builder: (_, scrollController) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'All Journeys',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: ListView.builder(
                      controller: scrollController,
                      itemCount: _journeys.length,
                      itemBuilder: (_, index) {
                        final j = _journeys[index];
                        final routeLabel = 'Route ${j['routeId'] ?? 'Bus'}';
                        final fareValue = _parseJourneyFare(j['fareCalculated']);
                        final status = (j['status'] as String?) ?? 'COMPLETED';
                        final fareText = status == 'IN_PROGRESS'
                            ? 'In Progress'
                            : 'LKR ${fareValue.toStringAsFixed(2)}';
                        return _JourneyCard(
                          from: routeLabel,
                          to: status == 'IN_PROGRESS' ? 'Active Trip' : 'Completed Trip',
                          fare: fareText,
                          date: _formatJourneyDate(j['startTimestamp'] ?? j['createdAt']),
                          status: status,
                          onTap: () {
                            Navigator.pop(ctx);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => JourneyDetailScreen(journey: j),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  String _getInitials(String name) {
    if (name.isEmpty) return 'P';
    final parts = name.trim().split(' ');
    if (parts.length > 1) {
      return (parts[0][0] + parts[parts.length - 1][0]).toUpperCase();
    }
    return parts[0][0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, authState) {
        String name = 'Passenger';
        String initials = 'P';
        final greeting = _getGreeting();

        if (authState is AuthAuthenticated) {
          final user = authState.user;
          final fullName = user['fullName'] ?? 'Passenger';
          name = fullName.split(' ')[0];
          initials = _getInitials(fullName);
        }

        return BlocBuilder<WalletBloc, WalletState>(
          builder: (context, walletState) {
            double balance = 0.0;
            final bool isWalletLoading = walletState is WalletLoading;

            if (walletState is WalletLoaded) {
              balance = walletState.balance;
            } else if (walletState is PaymentIntentSuccess) {
              balance = walletState.balance;
            }

            return RefreshIndicator(
              onRefresh: () async {
                final walletBloc = context.read<WalletBloc>();
                walletBloc.add(LoadWalletRequested());

                final authBloc = context.read<AuthBloc>();
                authBloc.add(ReloadUserRequested());

                await _loadJourneys();

                try {
                  await walletBloc.stream.firstWhere(
                    (s) => s is WalletLoaded || s is WalletError,
                  ).timeout(const Duration(seconds: 5));
                } catch (_) {}
              },
              color: const Color(0xFF28A745),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 100),
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Header ──
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            greeting,
                            style: GoogleFonts.inter(fontSize: 14, color: isDark ? Colors.white54 : Colors.black54),
                          ),
                          Text(
                            name,
                            style: GoogleFonts.inter(fontSize: 26, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
                          ),
                        ],
                      ),
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: const Color(0xFF28A745).withOpacity(0.15),
                        child: Text(
                          initials,
                          style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: const Color(0xFF28A745)),
                        ),
                      ),
                    ],
                  ).animate().fade(duration: 500.ms).slideX(begin: -0.05, end: 0),

                  const SizedBox(height: 24),

                  // ── Wallet Balance Strip ──
                  GestureDetector(
                    onTap: widget.onWalletTap,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF1B8C3A), Color(0xFF0D5C22)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: [
                              BoxShadow(color: const Color(0xFF28A745).withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 8)),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Wallet Balance', style: GoogleFonts.inter(color: Colors.white60, fontSize: 13)),
                                  const SizedBox(height: 6),
                                  Text(
                                    isWalletLoading ? '...' : 'LKR ${balance.toStringAsFixed(2)}',
                                    style: GoogleFonts.inter(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 26),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ).animate(delay: 100.ms).fade().slideY(begin: 0.1, end: 0),

                  const SizedBox(height: 24),

                  // ── Quick Actions ──
                  Text('Quick Actions', style: GoogleFonts.inter(color: isDark ? Colors.white70 : Colors.black87, fontSize: 14, fontWeight: FontWeight.w600))
                      .animate(delay: 150.ms).fade(),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _QuickAction(
                        icon: Icons.qr_code_rounded,
                        label: 'Board Bus',
                        color: const Color(0xFF28A745),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const QrTicketScreen()),
                          );
                        },
                      ),
                      const SizedBox(width: 12),
                      _QuickAction(icon: Icons.add_card_rounded, label: 'Top Up', color: const Color(0xFF2196F3), onTap: widget.onWalletTap),
                      const SizedBox(width: 12),
                      _QuickAction(icon: Icons.history_rounded, label: 'History', color: const Color(0xFF9C27B0), onTap: widget.onWalletTap),
                      const SizedBox(width: 12),
                      _QuickAction(
                        icon: Icons.map_outlined,
                        label: 'Track',
                        color: const Color(0xFFFF9800),
                        onTap: widget.onTrackTap,
                      ),
                    ],
                  ).animate(delay: 200.ms).fade(),

                  const SizedBox(height: 28),

                  // ── Recent Journeys Section ──
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Recent Journeys', style: GoogleFonts.inter(color: isDark ? Colors.white70 : Colors.black87, fontSize: 14, fontWeight: FontWeight.w600)),
                      GestureDetector(
                        onTap: _journeys.isEmpty ? null : () => _openAllJourneysSheet(context, isDark),
                        child: Text(
                          'See All',
                          style: GoogleFonts.inter(
                            color: _journeys.isEmpty ? Colors.grey : const Color(0xFF28A745),
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ).animate(delay: 250.ms).fade(),
                  const SizedBox(height: 14),

                  // Live Journey Cards
                  if (_isLoadingJourneys)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: CircularProgressIndicator(color: Color(0xFF28A745)),
                      ),
                    )
                  else if (_journeys.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withOpacity(0.04) : Colors.black.withOpacity(0.02),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: isDark ? Colors.white.withOpacity(0.07) : Colors.black.withOpacity(0.06)),
                      ),
                      child: Text(
                        'No journeys recorded yet. Tap Board Bus to take your first ride!',
                        style: GoogleFonts.inter(color: isDark ? Colors.white54 : Colors.black54, fontSize: 13),
                        textAlign: TextAlign.center,
                      ),
                    )
                  else
                    ..._journeys.take(3).toList().asMap().entries.map((entry) {
                      final j = entry.value;
                      final routeLabel = 'Route ${j['routeId'] ?? 'Bus'}';
                      final status = (j['status'] as String?) ?? 'COMPLETED';
                      final fareVal = _parseJourneyFare(j['fareCalculated']);
                      final fareText = status == 'IN_PROGRESS'
                          ? 'In Progress'
                          : 'LKR ${fareVal.toStringAsFixed(2)}';
                      return _JourneyCard(
                        from: routeLabel,
                        to: status == 'IN_PROGRESS' ? 'Active Trip' : 'Completed Trip',
                        fare: fareText,
                        date: _formatJourneyDate(j['startTimestamp'] ?? j['createdAt']),
                        status: status,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => JourneyDetailScreen(journey: j)),
                          );
                        },
                      ).animate(delay: Duration(milliseconds: 300 + entry.key * 80)).fade().slideY(begin: 0.1, end: 0);
                    }),
                ],
              ),
            ),
          );
        },
      );
      },
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickAction({required this.icon, required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withOpacity(0.2)),
          ),
          child: Column(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 6),
              Text(label, style: GoogleFonts.inter(color: isDark ? Colors.white70 : Colors.black87, fontSize: 11), textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}

class _JourneyCard extends StatelessWidget {
  final String from;
  final String to;
  final String fare;
  final String date;
  final String status;
  final VoidCallback? onTap;

  const _JourneyCard({
    required this.from,
    required this.to,
    required this.fare,
    required this.date,
    required this.status,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withOpacity(0.04) : Colors.black.withOpacity(0.02),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isDark ? Colors.white.withOpacity(0.07) : Colors.black.withOpacity(0.06)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: const Color(0xFF28A745).withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.directions_bus_rounded, color: Color(0xFF28A745), size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          from,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(color: isDark ? Colors.white : Colors.black87, fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(Icons.arrow_forward_rounded, color: isDark ? Colors.white38 : Colors.black38, size: 14),
                      ),
                      Flexible(
                        child: Text(
                          to,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(color: isDark ? Colors.white : Colors.black87, fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(date, style: GoogleFonts.inter(color: isDark ? Colors.white38 : Colors.black38, fontSize: 11)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(fare, style: GoogleFonts.inter(color: const Color(0xFF28A745), fontSize: 13, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(status, style: GoogleFonts.inter(color: isDark ? Colors.white38 : Colors.black38, fontSize: 10)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
