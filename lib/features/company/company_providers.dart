// Esmeralda Soto 2024-1861
import 'package:billify/core/network/api_client.dart';
import 'package:billify/features/company/data/company_repository.dart';
import 'package:billify/features/company/domain/company.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final companyRepositoryProvider = Provider<CompanyRepository>(
  (ref) => CompanyRepository(ref.watch(dioProvider)),
);

/// Datos de la empresa (`GET /empresa`). Se vuelve a pedir cada vez que se
/// abre la pantalla de empresa.
///
/// Sin reintento automático: si falla (por ejemplo, sin internet), el error
/// se muestra enseguida en `ErrorView` y el usuario reintenta con el botón.
final companyProvider = FutureProvider.autoDispose<Company>(
  (ref) => ref.watch(companyRepositoryProvider).fetch(),
  retry: (retryCount, error) => null,
);
