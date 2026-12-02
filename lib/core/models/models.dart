// Core data models shared across the app

double _parseDecimal(dynamic value) {
  if (value == null) return 0.0;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? 0.0;
  if (value is Map && value.containsKey(r'$numberDecimal')) {
    return double.tryParse(value[r'$numberDecimal'].toString()) ?? 0.0;
  }
  return 0.0;
}

class PassengerProfile {
  final String id;
  final String fullName;
  final String email;
  final double walletBalance;
  final String? nfcUid;
  final String role;

  const PassengerProfile({
    required this.id,
    required this.fullName,
    required this.email,
    required this.walletBalance,
    this.nfcUid,
    required this.role,
  });

  factory PassengerProfile.fromJson(Map<String, dynamic> json) {
    return PassengerProfile(
      id: json['_id'] ?? json['id'] ?? '',
      fullName: json['fullName'] ?? 'Passenger',
      email: json['email'] ?? '',
      walletBalance: _parseDecimal(json['walletBalance']),
      nfcUid: json['nfcUid'],
      role: json['role'] ?? 'passenger',
    );
  }

  String get initials {
    final parts = fullName.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return fullName.isNotEmpty ? fullName[0].toUpperCase() : 'P';
  }

  String get firstName {
    return fullName.trim().split(' ').first;
  }
}

class Transaction {
  final String id;
  final String type; // WALLET_TOPUP | JOURNEY_DEDUCTION
  final String? paymentProvider; // STRIPE | PAYHERE
  final String status; // PENDING | SUCCEEDED | FAILED
  final double amount;
  final DateTime createdAt;
  final String? stripePaymentIntentId;
  final String? orderId;
  final String? payherePaymentId;

  const Transaction({
    required this.id,
    required this.type,
    this.paymentProvider,
    this.status = 'SUCCEEDED',
    required this.amount,
    required this.createdAt,
    this.stripePaymentIntentId,
    this.orderId,
    this.payherePaymentId,
  });

  factory Transaction.fromJson(Map<String, dynamic> json) {
    return Transaction(
      id: json['_id'] ?? json['id'] ?? '',
      type: json['type'] ?? '',
      paymentProvider: json['paymentProvider'] as String?,
      status: (json['status'] as String?) ?? 'SUCCEEDED',
      amount: _parseDecimal(json['amount']),
      createdAt: DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
      stripePaymentIntentId: json['stripePaymentIntentId'] as String?,
      orderId: json['orderId'] as String?,
      payherePaymentId: json['payherePaymentId'] as String?,
    );
  }

  bool get isTopUp => type == 'WALLET_TOPUP';
  bool get isPending => status == 'PENDING';
  bool get isFailed => status == 'FAILED';
  bool get isSucceeded => status == 'SUCCEEDED';

  String get displayTitle {
    if (!isTopUp) return 'Journey Deduction';
    if (stripePaymentIntentId?.startsWith('sandbox_') == true) {
      return 'Wallet Top Up (Sandbox)';
    }
    if (paymentProvider == 'PAYHERE' ||
        (orderId?.startsWith('STPH-') ?? false) ||
        payherePaymentId != null) {
      return 'Wallet Top Up (PayHere)';
    }
    return 'Wallet Top Up (Stripe)';
  }
}
