import '../providers/locale_provider.dart';

/// Human-readable, localized name for a payment_method value from the API
/// (`cash`, `bank_transfer`, `cheque`, `credit_card`).
String paymentMethodLabel(LocaleProvider loc, String method) {
  switch (method) {
    case 'cash':
      return loc.t('create_sale_cash');
    case 'bank_transfer':
      return loc.t('sale_detail_bank_transfer');
    case 'cheque':
      return loc.t('sale_detail_cheque');
    case 'credit_card':
      return loc.t('sale_detail_credit_card');
    default:
      return method;
  }
}

/// Localized label for a payment's approval state.
String paymentStatusLabel(LocaleProvider loc, String status) {
  switch (status) {
    case 'pending':
      return loc.t('payments_status_pending');
    case 'rejected':
      return loc.t('payments_status_rejected');
    default:
      return loc.t('payments_status_approved');
  }
}
