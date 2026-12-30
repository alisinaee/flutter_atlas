/// Names that look like Supabase but are the project's own.
class SupabaseClient {
  Table from(String name) => Table();
}

class Table {
  void select() {}
  void insert(Object row) {}
}

void useOwn() {
  final SupabaseClient client = SupabaseClient();
  client.from('fake').select();
}
