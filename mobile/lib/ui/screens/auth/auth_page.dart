import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../state/app_controller.dart';

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _signInEmail = TextEditingController();
  final _signInPassword = TextEditingController();
  final _signUpName = TextEditingController();
  final _signUpEmail = TextEditingController();
  final _signUpPassword = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _signInEmail.dispose();
    _signInPassword.dispose();
    _signUpName.dispose();
    _signUpEmail.dispose();
    _signUpPassword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppController>();

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFFE4FBF4), Color(0xFFF4F8FF), Color(0xFFFFF1EA)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'Facial Palsy Recovery Studio',
                          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        const Text('안면 재활 진단과 자가기록을 하나의 앱에서 관리하세요.'),
                        const SizedBox(height: 18),
                        TabBar(
                          controller: _tabController,
                          tabs: const <Widget>[Tab(text: '로그인'), Tab(text: '회원가입')],
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 280,
                          child: TabBarView(
                            controller: _tabController,
                            children: <Widget>[
                              _buildSignIn(state),
                              _buildSignUp(state),
                            ],
                          ),
                        ),
                        if (state.authMessage.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 12),
                          Text(
                            state.authMessage,
                            style: const TextStyle(color: Color(0xFFB42318)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSignIn(AppController state) {
    return Column(
      children: <Widget>[
        TextField(
          controller: _signInEmail,
          decoration: const InputDecoration(labelText: '이메일'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _signInPassword,
          decoration: const InputDecoration(labelText: '비밀번호'),
          obscureText: true,
        ),
        const Spacer(),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: state.authBusy
                ? null
                : () {
                    state.signIn(
                      email: _signInEmail.text.trim(),
                      password: _signInPassword.text,
                    );
                  },
            child: Text(state.authBusy ? '처리 중...' : '로그인'),
          ),
        ),
      ],
    );
  }

  Widget _buildSignUp(AppController state) {
    return Column(
      children: <Widget>[
        TextField(
          controller: _signUpName,
          decoration: const InputDecoration(labelText: '이름'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _signUpEmail,
          decoration: const InputDecoration(labelText: '이메일'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _signUpPassword,
          decoration: const InputDecoration(labelText: '비밀번호 (8자 이상)'),
          obscureText: true,
        ),
        const Spacer(),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: state.authBusy
                ? null
                : () {
                    state.signUp(
                      email: _signUpEmail.text.trim(),
                      password: _signUpPassword.text,
                      displayName: _signUpName.text.trim(),
                    );
                  },
            child: Text(state.authBusy ? '처리 중...' : '회원가입 및 이메일 인증 요청'),
          ),
        ),
      ],
    );
  }
}
