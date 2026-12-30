import 'package:house_kit/house_kit.dart';

import '../data/gateways.dart';

class CartController extends BaseController {
  final OrderRepository repository = OrderRepository(GatewayClient(), null);

  Future<void> refresh() => repository.load();

  Future<void> submit() => repository.create({'items': 1});
}

class WishlistController extends CartController {}
