import '../../api/backend_client.dart';
import '../../core/models/app_models.dart';
import '../../data/local/local_store.dart';
import '../../state/auth_stage.dart';

class AuthCoordinator {
  AuthCoordinator({
    required BackendClient backendClient,
    required LocalStore localStore,
    required bool authEnabled,
    required void Function() onChanged,
  })  : _backendClient = backendClient,
        _localStore = localStore,
        _authEnabled = authEnabled,
        _onChanged = onChanged;

  final BackendClient _backendClient;
  final LocalStore _localStore;
  final bool _authEnabled;
  final void Function() _onChanged;

  AuthStage authStage = AuthStage.loading;
  UserProfile? user;
  String? _token;
  String? pendingEmail;

  String authMessage = '';
  bool authBusy = false;

  String? get token => _token;

  Future<void> initialize() async {
    if (!_authEnabled) {
      await _localStore.clearAuth();
      _token = null;
      pendingEmail = null;
      user = const UserProfile(
        id: 'local-user',
        email: '',
        displayName: '사용자',
        emailVerified: true,
      );
      _backendClient.setToken(null);
      authStage = AuthStage.authenticated;
      authMessage = '';
      authBusy = false;
      _onChanged();
      return;
    }

    final (storedToken, storedUser) = await _localStore.loadAuth();
    _token = storedToken;
    user = storedUser;
    _backendClient.setToken(storedToken);

    if (storedToken == null || storedToken.isEmpty || storedUser == null) {
      authStage = AuthStage.unauthenticated;
      _onChanged();
      return;
    }

    final me = await _backendClient.fetchMe();
    if (me != null && me['user'] is Map<String, dynamic>) {
      user = UserProfile.fromJson(me['user'] as Map<String, dynamic>);
      await _localStore.saveAuth(token: storedToken, user: user!);
      authStage = AuthStage.authenticated;
    } else {
      await _localStore.clearAuth();
      _token = null;
      user = null;
      authStage = AuthStage.unauthenticated;
    }

    _onChanged();
  }

  Future<void> signIn({required String email, required String password}) async {
    if (!_authEnabled) {
      authMessage = '';
      authStage = AuthStage.authenticated;
      _onChanged();
      return;
    }

    authBusy = true;
    authMessage = '';
    _onChanged();

    final result = await _backendClient.login(email: email, password: password);
    authBusy = false;

    if (result == null) {
      authMessage = '로그인 실패: 계정 정보 또는 서버 연결을 확인해주세요.';
      _onChanged();
      return;
    }

    if (result['requires_verification'] == true) {
      pendingEmail = email;
      authStage = AuthStage.awaitingVerification;
      authMessage = '이메일 인증이 필요합니다. 인증 코드를 입력해주세요.';
      _onChanged();
      return;
    }

    final token = result['token']?.toString();
    final rawUser = result['user'];
    if (token == null || rawUser is! Map<String, dynamic>) {
      authMessage = '로그인 응답이 올바르지 않습니다.';
      _onChanged();
      return;
    }

    _token = token;
    _backendClient.setToken(token);
    user = UserProfile.fromJson(rawUser);
    await _localStore.saveAuth(token: token, user: user!);

    authStage = AuthStage.authenticated;
    authMessage = '';
    _onChanged();
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    if (!_authEnabled) {
      authMessage = '';
      authStage = AuthStage.authenticated;
      _onChanged();
      return;
    }

    authBusy = true;
    authMessage = '';
    _onChanged();

    final result = await _backendClient.register(
      email: email,
      password: password,
      displayName: displayName,
    );

    authBusy = false;

    if (result == null) {
      authMessage = '회원가입 실패: 입력값 또는 서버 상태를 확인해주세요.';
      _onChanged();
      return;
    }

    pendingEmail = email;
    authStage = AuthStage.awaitingVerification;
    authMessage = '인증 코드가 이메일로 전송되었습니다.';
    _onChanged();
  }

  Future<void> verifyEmail(String code) async {
    if (!_authEnabled) {
      authMessage = '';
      authStage = AuthStage.authenticated;
      _onChanged();
      return;
    }

    final email = pendingEmail;
    if (email == null) {
      authMessage = '인증 대상 이메일이 없습니다. 다시 회원가입해주세요.';
      _onChanged();
      return;
    }

    authBusy = true;
    _onChanged();

    final result = await _backendClient.verifyEmail(email: email, code: code);
    authBusy = false;

    if (result == null) {
      authMessage = '이메일 인증 실패: 코드를 다시 확인해주세요.';
      _onChanged();
      return;
    }

    final token = result['token']?.toString();
    final rawUser = result['user'];
    if (token == null || rawUser is! Map<String, dynamic>) {
      authMessage = '인증 응답이 올바르지 않습니다.';
      _onChanged();
      return;
    }

    _token = token;
    _backendClient.setToken(token);
    user = UserProfile.fromJson(rawUser);
    await _localStore.saveAuth(token: token, user: user!);

    authStage = AuthStage.authenticated;
    authMessage = '';
    _onChanged();
  }

  Future<void> resendVerification() async {
    if (!_authEnabled) {
      return;
    }

    final email = pendingEmail;
    if (email == null) {
      return;
    }

    authBusy = true;
    _onChanged();

    final result = await _backendClient.resendVerification(email: email);
    authBusy = false;

    authMessage = result == null
        ? '재전송 실패: 잠시 후 다시 시도해주세요.'
        : '인증 코드 재전송 요청을 완료했습니다.';
    _onChanged();
  }

  Future<void> signOut() async {
    await _localStore.clearAuth();
    _token = null;
    pendingEmail = null;
    _backendClient.setToken(null);

    if (!_authEnabled) {
      user = const UserProfile(
        id: 'local-user',
        email: '',
        displayName: '사용자',
        emailVerified: true,
      );
      authStage = AuthStage.authenticated;
      authMessage = '';
      _onChanged();
      return;
    }

    user = null;
    authStage = AuthStage.unauthenticated;
    _onChanged();
  }
}
