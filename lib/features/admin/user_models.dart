import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';

/// Everything a state aware menu can do to an account. Only the actions that make sense for the account's current
/// state are offered, so an account that is already verified never shows Verify.
enum AccountAction {
  verify('verify', 'Verify account', Icons.verified_user_outlined, false,
      'Mark this account as verified so the person can sign in.'),
  unverify('unverify', 'Remove verification', Icons.gpp_maybe_outlined, true,
      'Remove verification? They are signed out and cannot sign in until the account is verified again.'),
  activate('activate', 'Switch on', Icons.play_circle_outline, false, 'Let this person sign in again.'),
  deactivate('deactivate', 'Switch off', Icons.pause_circle_outline, true,
      'Switch this account off? They are signed out everywhere and cannot sign in.'),
  archive('archive', 'Archive', Icons.inventory_2_outlined, true,
      'Archive this account? They are signed out everywhere and the account is hidden from normal lists.'),
  unarchive('unarchive', 'Restore from archive', Icons.unarchive_outlined, false,
      'Bring this account back from the archive.');

  const AccountAction(this.code, this.label, this.icon, this.danger, this.confirm);

  final String code;
  final String label;
  final IconData icon;
  final bool danger;
  final String confirm;

  String get done => switch (this) {
        AccountAction.verify => 'Account verified',
        AccountAction.unverify => 'Verification removed',
        AccountAction.activate => 'Account switched on',
        AccountAction.deactivate => 'Account switched off',
        AccountAction.archive => 'Account archived',
        AccountAction.unarchive => 'Account restored',
      };
}

const List<String> accountRoles = <String>['CLIENT', 'COLLECTOR', 'OPERATIONS', 'FINANCE', 'SUPPORT', 'ADMIN'];

String roleLabel(String role) {
  if (role.isEmpty) return role;
  final lower = role.toLowerCase();
  return '${lower[0].toUpperCase()}${lower.substring(1)}';
}

Color roleColor(GarbigoPalette p, String role) {
  switch (role.toUpperCase()) {
    case 'ADMIN':
      return p.danger;
    case 'FINANCE':
      return p.tertiary;
    case 'OPERATIONS':
      return p.secondary;
    case 'SUPPORT':
      return p.warning;
    case 'COLLECTOR':
      return p.success;
    default:
      return p.primary;
  }
}

/// One account as the auth service returns it.
class Account {
  Account(this.json);

  final Json json;

  String get id => (json['id'] ?? '').toString();
  String get username => (json['username'] ?? '').toString();
  String get email => (json['email'] ?? '').toString();
  String get phone => (json['phoneNumber'] ?? '').toString();
  String get address => (json['homeAddress'] ?? '').toString();
  String get picture => (json['profilePictureUrl'] ?? '').toString();
  String get role => (json['role'] ?? 'CLIENT').toString().toUpperCase();
  String get wastePreferences => (json['wastePreferences'] ?? '').toString();
  String get collectionSchedule => (json['collectionSchedule'] ?? '').toString();

  bool get verified => json['verified'] == true;
  bool get active => json['active'] != false;
  bool get archived => json['archived'] == true;

  DateTime? get joined => DateTime.tryParse((json['createdAt'] ?? '').toString());

  String get firstName => (json['firstName'] ?? '').toString();
  String get middleName => (json['middleName'] ?? '').toString();
  String get lastName => (json['lastName'] ?? '').toString();

  String get name {
    final full = [firstName, middleName, lastName].where((part) => part.trim().isNotEmpty).join(' ');
    if (full.isNotEmpty) return full;
    if (username.isNotEmpty) return username;
    return email.isEmpty ? 'Unnamed account' : email;
  }

  String get initial => name.isEmpty ? '?' : name[0].toUpperCase();

  String get state {
    if (archived) return 'Archived';
    if (!active) return 'Switched off';
    return 'Active';
  }

  /// What can be done to this account right now. Nobody can change their own state, and an archived account only
  /// offers a restore.
  List<AccountAction> actions({required bool isSelf}) {
    if (isSelf) return const [];
    if (archived) return const [AccountAction.unarchive];
    return [
      verified ? AccountAction.unverify : AccountAction.verify,
      active ? AccountAction.deactivate : AccountAction.activate,
      AccountAction.archive,
    ];
  }
}

/// Words for the security event names the service records.
String eventLabel(String type) {
  switch (type) {
    case 'USER_STATE_CHANGED':
      return 'Account changed by an administrator';
    case 'ADMIN_ROLE_CHANGED':
      return 'Role changed';
    case 'ADMIN_ROLE_GRANTED':
      return 'Administrator role granted';
    case 'EMAIL_VERIFIED':
      return 'Email verified';
    case 'EMAIL_CHANGED':
      return 'Email changed';
    case 'PASSWORD_CHANGED':
      return 'Password changed';
    case 'PASSWORD_RESET_COMPLETED':
      return 'Password reset';
    case 'SUSPICIOUS_SIGN_IN':
      return 'Suspicious sign in';
    case 'ACCOUNT_LOCKED':
      return 'Account locked after failed sign ins';
    case 'SESSION_REVOKED':
      return 'Session ended';
    case 'SESSIONS_REVOKED':
      return 'Sessions ended';
    case 'DEVICE_TRUSTED':
      return 'Device trusted';
    case 'DEVICE_TRUST_REVOKED':
      return 'Device trust removed';
    case 'DEVICE_REMOVED':
      return 'Device removed';
    case 'UNAUTHORIZED_SIGN_IN_REPORTED':
      return 'Sign in reported as not them';
    default:
      final words = type.toLowerCase().split('_').where((w) => w.isNotEmpty).toList();
      if (words.isEmpty) return type;
      words[0] = '${words[0][0].toUpperCase()}${words[0].substring(1)}';
      return words.join(' ');
  }
}

/// A readable form of the detail text a security event carries, such as "action=deactivate".
String eventDetail(String detail) {
  if (detail.isEmpty) return '';
  return detail.replaceAll('action=', '').replaceAll('reason=', '').replaceAll('previousRole=', 'was ').replaceAll('_', ' ');
}

String csvCell(String value) {
  final needsQuotes = value.contains(',') || value.contains('"') || value.contains('\n');
  final escaped = value.replaceAll('"', '""');
  return needsQuotes ? '"$escaped"' : escaped;
}
