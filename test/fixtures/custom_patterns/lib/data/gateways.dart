import 'package:house_kit/house_kit.dart';
import 'package:http/http.dart' as http;

class OrderRepository {
  OrderRepository(this.client, this.backup);

  final GatewayClient client;
  final GatewayClient? backup;

  Future<void> load() => client.send('/orders', method: 'GET');

  Future<void> create(Map<String, Object> order) =>
      client.send('/orders', method: 'POST', payload: order);

  Future<void> cancel(String id) async {
    await backup?.send('/orders/$id', method: 'DELETE');
  }

  void prime() {
    client
      ..send('/rates', method: 'GET')
      ..send('/taxes', method: 'GET');
  }

  Future<void> page(String path) => client.send(path, method: 'GET');

  Future<void> history() => page('/orders/history');

  Future<void> report() => Gateway.post(path: '/reports');
}

class AccountGateway extends GatewayClient {
  Future<void> me() => send('/me', method: 'GET', query: {'full': true});
}

class LegacyApi {
  Future<void> load(String path) =>
      http.get(Uri.parse('https://example.com$path'));

  Future<void> banners() => load('/banners');
}
