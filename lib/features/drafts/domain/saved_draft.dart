import 'package:billify/features/clients/domain/client.dart';
import 'package:billify/features/invoicing/domain/invoice_draft.dart';
import 'package:billify/features/products/domain/product.dart';

/// Borrador guardado en el API (GET /borradores). Se puede retomar en la
/// pantalla de emisión, imprimir como proforma o eliminar.
class SavedDraft {
  const SavedDraft({
    required this.id,
    required this.name,
    this.type,
    this.client,
    this.items = const [],
    this.notes = '',
    this.total,
    this.complete = false,
    this.calculationError,
    this.updatedAt,
  });

  factory SavedDraft.fromJson(Map<String, dynamic> json) {
    final rawType = '${json['tipo_ecf'] ?? ''}';
    final clientId = json['cliente_id']?.toString();
    final rnc = json['rnc_receptor']?.toString();
    final clientName = json['razon_social_receptor']?.toString();
    final rawItems = json['items'];

    return SavedDraft(
      id: '${json['id'] ?? ''}',
      name: '${json['nombre'] ?? ''}'.trim(),
      type: InvoiceType.values
          .where((type) => '${type.code}' == rawType)
          .firstOrNull,
      client: (clientId?.isNotEmpty ?? false) || (rnc?.isNotEmpty ?? false)
          ? Client(
              id: clientId ?? '',
              name: clientName?.isNotEmpty == true
                  ? clientName!
                  : (rnc ?? 'Cliente'),
              rnc: rnc,
            )
          : null,
      items: rawItems is List
          ? [
              for (final item in rawItems)
                if (item is Map<String, dynamic>) _itemFromJson(item),
            ]
          : const [],
      notes: '${json['notas'] ?? ''}',
      total: double.tryParse('${json['total']}'),
      complete: json['completo'] == true,
      calculationError: json['error_calculo']?.toString(),
      updatedAt: DateTime.tryParse(
        '${json['actualizado'] ?? json['creado'] ?? ''}',
      ),
    );
  }

  // El borrador guarda la línea con los datos del producto; con eso se arma
  // el producto sin volver a pedirlo al catálogo.
  static InvoiceDraftItem _itemFromJson(Map<String, dynamic> json) {
    final price = double.tryParse('${json['precio_unitario']}') ?? 0;
    return InvoiceDraftItem(
      product: Product(
        id: '${json['producto_id'] ?? ''}',
        name: '${json['descripcion'] ?? 'Producto'}',
        price: price,
        itbisRate: int.tryParse('${json['tasa_itbis']}'),
      ),
      quantity: double.tryParse('${json['cantidad']}') ?? 1,
      discount: double.tryParse('${json['descuento'] ?? 0}') ?? 0,
    );
  }

  final String id;
  final String name;
  final InvoiceType? type;
  final Client? client;
  final List<InvoiceDraftItem> items;
  final String notes;
  final double? total;
  final bool complete;

  /// Por qué el API no pudo calcularlo (`error_calculo`), si está incompleto.
  final String? calculationError;
  final DateTime? updatedAt;

  InvoiceDraft toInvoiceDraft() => InvoiceDraft(
    type: type ?? InvoiceType.consumo,
    client: client,
    items: items,
    notes: notes,
  );

  /// Cuerpo de POST/PUT /borradores a partir de lo que hay en pantalla.
  static Map<String, dynamic> payload(InvoiceDraft draft, String name) => {
    'nombre': name,
    'tipo_ecf': '${draft.type.code}',
    if (draft.client != null) ...{
      if (draft.client!.id.isNotEmpty) 'cliente_id': draft.client!.id,
      'rnc_receptor': ?draft.client!.rnc,
      'razon_social_receptor': draft.client!.name,
    },
    'notas': draft.notes.trim(),
    'items': [
      for (final item in draft.items)
        {
          if (item.product.id.isNotEmpty) 'producto_id': item.product.id,
          'descripcion': item.product.name,
          'cantidad': item.quantity,
          'precio_unitario': item.unitPrice,
          'tasa_itbis': ?item.product.itbisRate,
          if (item.discount > 0) 'descuento': item.discount,
        },
    ],
  };
}
