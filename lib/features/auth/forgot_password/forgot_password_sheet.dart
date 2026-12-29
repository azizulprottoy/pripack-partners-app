import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/network/api_endpoints.dart';
import '../../../core/network/dio_client.dart';
import '../../../res/theme/app_colors.dart';
import '../../../res/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/custom_text_field.dart';
import '../../../shared/widgets/snack_message.dart';

void showPartnerForgotPasswordSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const _PartnerForgotPasswordSheet(),
  );
}

class _PartnerForgotPasswordSheet extends StatefulWidget {
  const _PartnerForgotPasswordSheet();

  @override
  State<_PartnerForgotPasswordSheet> createState() => _PartnerForgotPasswordSheetState();
}

class _PartnerForgotPasswordSheetState extends State<_PartnerForgotPasswordSheet> {
  final _dio = Get.find<DioClient>();
  final _identifierCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  int _step = 0;
  String _resetToken = '';
  bool _loading = false;
  bool _obscure = true;
  String _error = '';

  String _extractError(Object e, String fallback) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map && data['message'] != null) return data['message'].toString();
    }
    return fallback;
  }

  Future<void> _sendCode() async {
    final id = _identifierCtrl.text.trim();
    if (id.isEmpty) {
      setState(() => _error = 'Please enter your registered email or phone.');
      return;
    }
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      await _dio.post(ApiEndpoints.forgotPassword, data: {'emailOrPhone': id});
      if (!mounted) return;
      setState(() => _step = 1);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _extractError(e, 'Could not send reset code.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyCode() async {
    final code = _codeCtrl.text.trim();
    if (code.isEmpty) {
      setState(() => _error = 'Please enter the verification code.');
      return;
    }
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final res = await _dio.post(ApiEndpoints.verifyResetCode, data: {
        'emailOrPhone': _identifierCtrl.text.trim(),
        'code': code,
      });
      final data = res.data;
      final token = data is Map ? (data['resetToken'] ?? data['token'] ?? '').toString() : '';
      if (token.isEmpty) {
        setState(() => _error = 'Invalid verification response.');
        return;
      }
      if (!mounted) return;
      setState(() {
        _resetToken = token;
        _step = 2;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _extractError(e, 'Invalid or expired code.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resetPassword() async {
    final pass = _passwordCtrl.text;
    if (pass.length < 6) {
      setState(() => _error = 'Password must be at least 6 characters.');
      return;
    }
    if (pass != _confirmCtrl.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      await _dio.post(ApiEndpoints.resetPassword, data: {
        'resetToken': _resetToken,
        'newPassword': pass,
      });
      if (!mounted) return;
      Navigator.of(context).pop();
      SnackMessage.success('Password reset successful. Please sign in.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _extractError(e, 'Failed to reset password.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _step == 0
                    ? 'Forgot Password'
                    : _step == 1
                        ? 'Verify Code'
                        : 'Set New Password',
                style: AppTextStyles.h3,
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_step == 0) ...[
            const Text(
              'Enter your registered email or phone number to receive a reset code.',
              style: AppTextStyles.bodyMuted,
            ),
            const SizedBox(height: 14),
            CustomTextField(
              label: 'Email or Phone',
              hint: 'Enter your registered email or phone',
              controller: _identifierCtrl,
              keyboardType: TextInputType.emailAddress,
            ),
          ] else if (_step == 1) ...[
            Text('Enter the code sent for ${_identifierCtrl.text.trim()}.', style: AppTextStyles.bodyMuted),
            const SizedBox(height: 14),
            CustomTextField(
              label: 'Verification Code',
              hint: '6-digit code',
              controller: _codeCtrl,
              keyboardType: TextInputType.number,
            ),
          ] else ...[
            CustomTextField(
              label: 'New Password',
              hint: 'At least 6 characters',
              controller: _passwordCtrl,
              obscureText: _obscure,
              suffixIcon: IconButton(
                icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            const SizedBox(height: 12),
            CustomTextField(
              label: 'Confirm Password',
              hint: 'Re-enter new password',
              controller: _confirmCtrl,
              obscureText: _obscure,
            ),
          ],
          if (_error.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(_error, style: const TextStyle(color: AppColors.error, fontSize: 13)),
          ],
          const SizedBox(height: 18),
          CustomButton(
            text: _step == 0 ? 'Send Code' : _step == 1 ? 'Verify Code' : 'Reset Password',
            isLoading: _loading,
            onPressed: _step == 0
                ? _sendCode
                : _step == 1
                    ? _verifyCode
                    : _resetPassword,
          ),
        ],
      ),
    );
  }
}
