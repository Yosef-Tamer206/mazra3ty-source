import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/app_strings.dart';
import 'app_exception.dart';

/// Turns the raw Postgres/PostgREST/Auth/network failures the user should
/// never see into a short Arabic sentence that tells them what happened.
String friendlyErrorMessage(Object error) {
  if (error is AppException) return error.message;
  if (error is PostgrestException) {
    switch (error.code) {
      case '42501':
        return AppStrings.permissionDeniedInFarm;
      case '22P02':
        return AppStrings.invalidDataError;
      case '23505':
        return AppStrings.errorDuplicate;
      case '23503':
        return AppStrings.errorRelatedData;
      case '23502':
      case '23514':
        return AppStrings.invalidDataError;
      case 'PGRST116':
        return AppStrings.errorNotFound;
      case '57014':
        return AppStrings.errorTimeout;
      case 'P0001':
        return _raisedMessage(error.message);
      case '08000':
      case '08003':
      case '08006':
        return AppStrings.errorNetwork;
    }
    if (error.message.toLowerCase().contains('jwt')) {
      return AppStrings.errorSessionExpired;
    }
    return AppStrings.errorGeneric;
  }

  if (error is AuthException) {
    final code = (error.code ?? '').toLowerCase();
    final msg = error.message.toLowerCase();
    if (code == 'invalid_credentials' || msg.contains('invalid login')) {
      return AppStrings.errorAuthInvalid;
    }
    if (code == 'email_exists' || msg.contains('already registered')) {
      return AppStrings.errorAuthEmailTaken;
    }
    if (code == 'weak_password' || msg.contains('password should be')) {
      return AppStrings.errorAuthWeakPassword;
    }
    if (msg.contains('email not confirmed')) {
      return AppStrings.errorAuthNotConfirmed;
    }
    if (msg.contains('rate limit') || msg.contains('too many')) {
      return AppStrings.errorTooManyTries;
    }
    return AppStrings.errorAuthGeneric;
  }

  if (error is SocketException ||
      error is TimeoutException ||
      error is HttpException) {
    return AppStrings.errorNetwork;
  }

  final text = error.toString();
  if (text.contains('SocketException') ||
      text.contains('Failed host lookup') ||
      text.contains('ClientException') ||
      text.contains('Connection closed') ||
      text.contains('Connection reset')) {
    return AppStrings.errorNetwork;
  }
  if (text.contains('TimeoutException')) {
    return AppStrings.errorTimeout;
  }
  if (text.contains('PostgrestException') ||
      text.contains('AuthException') ||
      text.contains('supabase')) {
    return AppStrings.errorGeneric;
  }
  // A sentence we wrote ourselves (an Exception with Arabic text) is more
  // useful to the user than "unexpected error", so show it as it is.
  final raised = text.replaceFirst(RegExp(r'^Exception:\s*'), '').trim();
  if (raised.isNotEmpty && RegExp(r'[\u0600-\u06FF]').hasMatch(raised)) {
    return raised;
  }
  return AppStrings.errorGeneric;
}

/// Messages raised by our own database functions (P0001). They are written as
/// stable codes so the app can translate them instead of printing them raw.
String _raisedMessage(String raw) {
  final m = raw.toUpperCase();
  if (m.contains('NOT_AUTHORIZED')) return AppStrings.errorNotAuthorized;
  if (m.contains('CANNOT_DELETE_SELF')) return AppStrings.errorCannotDeleteSelf;
  if (m.contains('CANNOT_DELETE_ADMIN')) return AppStrings.errorCannotDeleteAdmin;
  if (m.contains('ACCOUNT_HAS_FARMS')) return AppStrings.errorAccountHasFarms;
  if (m.contains('ACCOUNT_NOT_FOUND')) return AppStrings.errorNotFound;
  return AppStrings.errorGeneric;
}
