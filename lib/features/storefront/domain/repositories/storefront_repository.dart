import '../entities/storefront.dart';

abstract interface class StorefrontRepository {
  Future<Storefront> fetchStorefront();
}
