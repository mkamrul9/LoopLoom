import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../ui/app_theme.dart';
import 'account_controller.dart';
import 'account_service.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController(), _password = TextEditingController();
  bool _creating = false, _busy = false, _prepared = false, _hidden = true;
  String? _error, _notice;

  AccountController get _account => AccountScope.of(context)!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prepared) return;
    _prepared = true;
    // Connect early so a browser still treats sign-in as a direct tap.
    final account = _account;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _run(account.prepare, quiet: true),
    );
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(
    Future<void> Function() action, {
    bool quiet = false,
  }) async {
    if (_busy || !mounted) return;
    setState(() {
      _busy = !quiet;
      _error = _notice = null;
    });
    String? error;
    try {
      await action();
    } on AccountCancelled {
      // The learner closed the window.
    } on AccountException catch (failure) {
      error = failure.message;
    } catch (_) {
      error = 'Something went wrong. Please try again.';
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final email = _email.text.trim(), password = _password.text;
    await _run(
      () => _creating
          ? _account.createAccount(email, password)
          : _account.signIn(email, password),
    );
    if (mounted && _account.user != null) _password.clear();
  }

  Future<void> _reset() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = 'Type your email above first.');
      return;
    }
    await _run(() => _account.sendPasswordReset(email));
    if (mounted && _error == null) {
      setState(
        () => _notice =
            'If that email has an account, a reset link is on its way.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = _account;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Account'),
        // Opened from a link, there is no earlier page to go back to.
        leading: Navigator.canPop(context)
            ? null
            : IconButton(
                tooltip: 'Go to Today',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.go('/'),
              ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
              children: account.user == null
                  ? _signedOut(account)
                  : _signedIn(account, account.user!),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _feedback() => [
    if (_error ??
            _notice ??
            (_account.endedElsewhere
                ? 'You’ve been signed out because your account changed on another device. Your work is still here. Sign in again to back it up.'
                : null)
        case final message?)
      Semantics(
        liveRegion: true,
        child: Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _error == null
                ? context.palette.accentWash
                : Theme.of(context).colorScheme.errorContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            message,
            style: TextStyle(
              color: _error == null
                  ? context.palette.ink
                  : Theme.of(context).colorScheme.onErrorContainer,
            ),
          ),
        ),
      ),
  ];

  List<Widget> _signedOut(AccountController account) => [
    Text(
      _creating ? 'Create your account' : 'Sign in',
      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
    ),
    const SizedBox(height: 6),
    Text(
      'Back up your work and use it on any device. What you’ve done here comes with you.',
      style: TextStyle(color: context.palette.muted),
    ),
    const SizedBox(height: 22),
    ..._feedback(),
    OutlinedButton(
      key: const Key('google-sign-in'),
      onPressed: _busy ? null : () => _run(account.signInWithGoogle),
      child: const Text('Continue with Google'),
    ),
    const SizedBox(height: 18),
    Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'or use email',
            style: TextStyle(fontSize: 14, color: context.palette.muted),
          ),
        ),
        const Expanded(child: Divider()),
      ],
    ),
    const SizedBox(height: 18),
    Form(
      key: _form,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              key: const Key('account-email'),
              controller: _email,
              enabled: !_busy,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Email'),
              validator: (value) =>
                  RegExp(
                    r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                  ).hasMatch(value?.trim() ?? '')
                  ? null
                  : 'Enter your email address.',
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const Key('account-password'),
              controller: _password,
              enabled: !_busy,
              obscureText: _hidden,
              autofillHints: [
                _creating ? AutofillHints.newPassword : AutofillHints.password,
              ],
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Password',
                helperText: _creating ? 'At least 8 characters' : null,
                suffixIcon: IconButton(
                  tooltip: _hidden ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _hidden
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () => setState(() => _hidden = !_hidden),
                ),
              ),
              validator: (value) => (value ?? '').isEmpty
                  ? 'Enter your password.'
                  : _creating && value!.length < 8
                  ? 'Use at least 8 characters.'
                  : null,
            ),
          ],
        ),
      ),
    ),
    const SizedBox(height: 18),
    FilledButton(
      key: const Key('account-submit'),
      onPressed: _busy ? null : _submit,
      child: Text(
        _busy
            ? 'One moment…'
            : _creating
            ? 'Create account'
            : 'Sign in',
      ),
    ),
    const SizedBox(height: 6),
    TextButton(
      onPressed: _busy
          ? null
          : () => setState(() {
              _creating = !_creating;
              _error = _notice = null;
            }),
      child: Text(
        _creating ? 'I already have an account' : 'New here? Create an account',
      ),
    ),
    if (!_creating)
      TextButton(
        onPressed: _busy ? null : _reset,
        child: const Text('Forgot your password?'),
      ),
    const SizedBox(height: 10),
    Text(
      'You don’t need an account to practice.',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 14, color: context.palette.muted),
    ),
    TextButton(
      onPressed: () => launchUrl(
        Uri.https('looploom-coach-2026.web.app', '/privacy.html'),
        mode: LaunchMode.externalApplication,
      ),
      child: const Text('How we handle your data'),
    ),
  ];

  List<Widget> _signedIn(AccountController account, AccountUser user) => [
    const Text(
      'You’re signed in',
      style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
    ),
    const SizedBox(height: 6),
    Text(user.email, style: TextStyle(color: context.palette.muted)),
    const SizedBox(height: 22),
    ..._feedback(),
    if (account.status == SyncStatus.differentAccount)
      _card([
        const Text(
          'This device has work from another account',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        const Text(
          'We haven’t mixed the two. Replace it with your work, or sign out and use the other account.',
        ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _busy ? null : () => _replace(account),
          child: const Text('Use my work here'),
        ),
      ])
    else
      _card([
        Row(
          children: [
            Icon(switch (account.status) {
              SyncStatus.failed => Icons.cloud_off_outlined,
              SyncStatus.syncing => Icons.sync,
              _ => Icons.cloud_done_outlined,
            }, color: context.palette.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Text(switch (account.status) {
                SyncStatus.syncing => 'Saving your work…',
                SyncStatus.failed =>
                  'Not backed up yet. Your work is safe on this device.',
                SyncStatus.synced =>
                  'Backed up at ${TimeOfDay.fromDateTime(account.syncedAt!).format(context)}',
                _ => 'Getting your work ready…',
              }),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: account.status == SyncStatus.syncing
                ? null
                : account.syncNow,
            child: Text(
              account.status == SyncStatus.failed ? 'Try again' : 'Back up now',
            ),
          ),
        ),
      ]),
    const SizedBox(height: 16),
    OutlinedButton(
      onPressed: _busy ? null : () => _signOut(account),
      child: const Text('Sign out'),
    ),
    const SizedBox(height: 28),
    TextButton(
      style: TextButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.error,
      ),
      onPressed: _busy ? null : () => _delete(account, user),
      child: const Text('Delete my account'),
    ),
  ];

  Widget _card(List<Widget> children) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: context.palette.sheet,
      border: Border.all(color: context.palette.line),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );

  Future<bool> _confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _replace(AccountController account) async {
    if (await _confirm(
      'Replace the work on this device?',
      'Anything here that wasn’t backed up to the other account will be lost.',
      'Replace',
    )) {
      await _run(account.replaceDeviceWork);
    }
  }

  Future<void> _signOut(AccountController account) async {
    var done = false;
    await _run(() async => done = await account.signOut());
    if (done || !mounted || _error != null) return;
    if (await _confirm(
      'Sign out without a backup?',
      'Your latest work isn’t backed up. Signing out removes it from this device.',
      'Sign out anyway',
    )) {
      await _run(() => account.signOut(evenIfUnsaved: true));
    }
  }

  Future<void> _delete(AccountController account, AccountUser user) async {
    final password = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete your account?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This permanently deletes your account and the online copy of your work. It can’t be undone. Work on this device stays here.',
            ),
            const SizedBox(height: 16),
            if (user.usesPassword)
              TextField(
                controller: password,
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                decoration: const InputDecoration(labelText: 'Your password'),
              )
            else
              const Text('Google will ask you to confirm it’s you.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep account'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    final typed = password.text;
    // The closing dialog still shows the field for a moment.
    Future<void>.delayed(const Duration(seconds: 1), password.dispose);
    if (confirmed != true || !mounted) return;
    if (user.usesPassword && typed.isEmpty) {
      setState(() => _error = 'Enter your password to delete the account.');
      return;
    }
    await _run(
      () => account.deleteAccount(password: user.usesPassword ? typed : null),
    );
  }
}
