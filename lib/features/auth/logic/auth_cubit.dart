import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/repositories/auth_repo.dart';

abstract class AuthState {}

class AuthInitial extends AuthState {}
class AuthLoading extends AuthState {}
class Authenticated extends AuthState {
  final String name;
  final String phone;
  final String? message;
  Authenticated(this.name, this.phone, {this.message});
}
class Unauthenticated extends AuthState {}
class AuthError extends AuthState {
  final String message;
  AuthError(this.message);
}

class AuthCubit extends Cubit<AuthState> {
  final AuthRepo _authRepo;

  AuthCubit(this._authRepo) : super(AuthInitial()) {
    checkAuth();
  }

  void checkAuth() {
    if (_authRepo.isLoggedIn()) {
      emit(Authenticated(_authRepo.userName ?? '', _authRepo.userPhone ?? ''));
    } else {
      emit(Unauthenticated());
    }
  }

  Future<void> login(String phone) async {
    emit(AuthLoading());
    try {
      final data = await _authRepo.login(phone: phone);
      emit(Authenticated(
        data['user']['name'],
        data['user']['phone'],
        message: data['message'],
      ));
    } catch (e) {
      emit(AuthError(e.toString()));
    }
  }

  Future<void> register(String name, String phone) async {
    emit(AuthLoading());
    try {
      final data = await _authRepo.register(name: name, phone: phone);
      emit(Authenticated(
        data['user']['name'],
        data['user']['phone'],
        message: data['message'],
      ));
    } catch (e) {
      emit(AuthError(e.toString()));
    }
  }

  Future<void> logout() async {
    await _authRepo.signOut();
    emit(Unauthenticated());
  }
}
