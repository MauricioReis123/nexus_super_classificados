import 'package:flutter/foundation.dart';
import 'segment_context_service.dart';

enum MatrixFieldKind {
  text,
  cpf,
  cnpj,
  cpfOrCnpj,
  oab,
  cep,
  phone,
  currency,
  ncm,
  cfop,
  email,
  select,
  checkbox,
}

class MatrixFormFieldSchema {
  final String key;
  final String label;
  final MatrixFieldKind kind;
  final bool required;
  final String hint;
  final List<String> options;

  const MatrixFormFieldSchema({
    required this.key,
    required this.label,
    required this.kind,
    this.required = false,
    this.hint = '',
    this.options = const [],
  });
}

/// Serviço 06 — Engine de Formulários Dinâmicos e Máscaras Validáveis Multi-Segmento.
class FormulariosService extends ChangeNotifier {
  final SegmentContextService _segmentContext;

  FormulariosService(this._segmentContext);

  List<MatrixFormFieldSchema> schemaForActiveSegment() {
    final seg = _segmentContext.profile.segmentId;
    final common = <MatrixFormFieldSchema>[
      MatrixFormFieldSchema(
        key: 'customer_name',
        label: 'Nome do ${_segmentContext.term('customer', fallback: 'Cliente')}',
        kind: MatrixFieldKind.text,
        required: true,
        hint: 'Nome completo ou Razão Social',
      ),
      const MatrixFormFieldSchema(
        key: 'tax_id',
        label: 'CPF / CNPJ',
        kind: MatrixFieldKind.cpfOrCnpj,
        required: true,
        hint: '000.000.000-00 ou 00.000.000/0001-00',
      ),
      const MatrixFormFieldSchema(
        key: 'phone',
        label: 'Telefone / WhatsApp',
        kind: MatrixFieldKind.phone,
        required: true,
        hint: '(11) 99999-9999',
      ),
      const MatrixFormFieldSchema(
        key: 'cep',
        label: 'CEP',
        kind: MatrixFieldKind.cep,
        hint: '00000-000',
      ),
    ];

    if (seg == 'advocacia') {
      return [
        ...common,
        const MatrixFormFieldSchema(
          key: 'oab_number',
          label: 'Registro OAB / Seccional',
          kind: MatrixFieldKind.oab,
          required: true,
          hint: 'OAB/SP 123456',
        ),
        const MatrixFormFieldSchema(
          key: 'case_number',
          label: 'Número CNJ do Processo',
          kind: MatrixFieldKind.text,
          hint: '0000000-00.2026.8.26.0100',
        ),
      ];
    }
    if (seg == 'gestao_tributaria') {
      return [
        ...common,
        const MatrixFormFieldSchema(
          key: 'ncm',
          label: 'Código NCM',
          kind: MatrixFieldKind.ncm,
          hint: '8 dígitos NCM',
        ),
        const MatrixFormFieldSchema(
          key: 'cfop',
          label: 'CFOP',
          kind: MatrixFieldKind.cfop,
          hint: 'Ex: 5102',
        ),
        const MatrixFormFieldSchema(
          key: 'tax_amount',
          label: 'Valor da Operação',
          kind: MatrixFieldKind.currency,
        ),
      ];
    }
    return common;
  }

  static String digitsOnly(String raw) => raw.replaceAll(RegExp(r'\D'), '');

  static bool isValidCpf(String raw) {
    final d = digitsOnly(raw);
    if (d.length != 11 || RegExp(r'^(\d)\1{10}$').hasMatch(d)) return false;
    var sum = 0;
    for (int i = 0; i < 9; i++) {
      sum += int.parse(d[i]) * (10 - i);
    }
    var rem = (sum * 10) % 11;
    if (rem == 10) rem = 0;
    if (rem != int.parse(d[9])) return false;

    sum = 0;
    for (int i = 0; i < 10; i++) {
      sum += int.parse(d[i]) * (11 - i);
    }
    rem = (sum * 10) % 11;
    if (rem == 10) rem = 0;
    return rem == int.parse(d[10]);
  }

  static bool isValidCnpj(String raw) {
    final d = digitsOnly(raw);
    if (d.length != 14 || RegExp(r'^(\d)\1{13}$').hasMatch(d)) return false;
    const w1 = [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
    const w2 = [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
    var sum = 0;
    for (int i = 0; i < 12; i++) {
      sum += int.parse(d[i]) * w1[i];
    }
    var r1 = sum % 11;
    final d1 = r1 < 2 ? 0 : 11 - r1;
    if (d1 != int.parse(d[12])) return false;

    sum = 0;
    for (int i = 0; i < 13; i++) {
      sum += int.parse(d[i]) * w2[i];
    }
    var r2 = sum % 11;
    final d2 = r2 < 2 ? 0 : 11 - r2;
    return d2 == int.parse(d[13]);
  }

  static String formatCpfOrCnpj(String raw) {
    final d = digitsOnly(raw);
    if (d.length == 11) {
      return '${d.substring(0, 3)}.${d.substring(3, 6)}.${d.substring(6, 9)}-${d.substring(9)}';
    }
    if (d.length == 14) {
      return '${d.substring(0, 2)}.${d.substring(2, 5)}.${d.substring(5, 8)}/${d.substring(8, 12)}-${d.substring(12)}';
    }
    return raw;
  }

  String? validateField(MatrixFormFieldSchema field, String value) {
    final v = value.trim();
    if (field.required && v.isEmpty) {
      return '${field.label} é obrigatório.';
    }
    if (v.isEmpty) return null;

    switch (field.kind) {
      case MatrixFieldKind.cpf:
        return isValidCpf(v) ? null : 'CPF inválido.';
      case MatrixFieldKind.cnpj:
        return isValidCnpj(v) ? null : 'CNPJ inválido.';
      case MatrixFieldKind.cpfOrCnpj:
        final d = digitsOnly(v);
        if (d.length == 11) return isValidCpf(v) ? null : 'CPF inválido.';
        if (d.length == 14) return isValidCnpj(v) ? null : 'CNPJ inválido.';
        return 'Informe um CPF (11 dígitos) ou CNPJ (14 dígitos).';
      case MatrixFieldKind.cep:
        return digitsOnly(v).length == 8 ? null : 'CEP inválido (8 dígitos).';
      case MatrixFieldKind.ncm:
        return digitsOnly(v).length == 8 ? null : 'NCM deve conter 8 dígitos.';
      case MatrixFieldKind.cfop:
        return digitsOnly(v).length == 4 ? null : 'CFOP deve conter 4 dígitos.';
      case MatrixFieldKind.email:
        return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)
            ? null
            : 'E-mail inválido.';
      case MatrixFieldKind.oab:
        return RegExp(r'^[A-Za-z0-9\/\s\-]{4,20}$').hasMatch(v)
            ? null
            : 'Registro OAB inválido.';
      default:
        return null;
    }
  }
}
