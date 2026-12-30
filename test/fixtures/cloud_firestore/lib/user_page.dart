import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'user.dart';
import 'user_repository.dart';

class UserCubit extends Cubit<int> {
  UserCubit(this.repository) : super(0);

  final UserRepository repository;

  Future<void> add(String name) => repository.create(User(name));
}

class UserPage extends StatelessWidget {
  const UserPage({super.key, required this.repository});

  final UserRepository repository;

  @override
  Widget build(BuildContext context) => ElevatedButton(
        onPressed: () => context.read<UserCubit>().add('Ann'),
        child: const Text('Add user'),
      );
}
