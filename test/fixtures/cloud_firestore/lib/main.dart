import 'package:flutter/material.dart';

import 'user_page.dart';
import 'user_repository.dart';

void main() => runApp(MaterialApp(home: UserPage(repository: UserRepository())));
