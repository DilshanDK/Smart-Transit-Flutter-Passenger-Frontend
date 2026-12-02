abstract class WalletEvent {
  const WalletEvent();
}

class LoadWalletRequested extends WalletEvent {
  const LoadWalletRequested();
}

class CreatePaymentIntentRequested extends WalletEvent {
  final double amount;
  const CreatePaymentIntentRequested(this.amount);
}

class InitPayHerePaymentRequested extends WalletEvent {
  final double amount;
  const InitPayHerePaymentRequested(this.amount);
}

class RefreshBalanceRequested extends WalletEvent {
  const RefreshBalanceRequested();
}

class ResetWallet extends WalletEvent {
  const ResetWallet();
}
