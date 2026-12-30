import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'todo_repository.dart';

class TodoCubit extends Cubit<int> {
  TodoCubit(this.repository) : super(0);

  final TodoRepository repository;

  Future<void> add() => repository.add('Milk');
}

class TodoPage extends StatelessWidget {
  const TodoPage({super.key});

  @override
  Widget build(BuildContext context) => ElevatedButton(
        onPressed: () => context.read<TodoCubit>().add(),
        child: const Text('Add todo'),
      );
}
