import '../models/classifieds_models.dart';

/// Taxonomia Completa, Campos Dinâmicos por Categoria e Regras de Validação
/// do Nexus Super Classificados.

class ClassifiedSpecField {
  final String key;
  final String label;
  final String fieldType; // 'text', 'number', 'select', 'bool'
  final bool requiredField;
  final String hint;
  final List<String> options;

  const ClassifiedSpecField({
    required this.key,
    required this.label,
    required this.fieldType,
    this.requiredField = false,
    this.hint = '',
    this.options = const [],
  });
}

class ClassifiedCategorySchema {
  final ClassifiedCategory category;
  final String headline;
  final String accentHex;
  final List<String> subcategories;
  final List<ClassifiedSpecField> specFields;
  final List<String> seasonalKeywords;

  const ClassifiedCategorySchema({
    required this.category,
    required this.headline,
    required this.accentHex,
    required this.subcategories,
    required this.specFields,
    required this.seasonalKeywords,
  });
}

class ClassifiedBoostPlanInfo {
  final BoostTier tier;
  final String badgeLabel;
  final String visibilityMultiplierLabel;
  final List<String> perks;

  const ClassifiedBoostPlanInfo({
    required this.tier,
    required this.badgeLabel,
    required this.visibilityMultiplierLabel,
    required this.perks,
  });
}

class ClassifiedsTaxonomy {
  static const Map<ClassifiedCategory, ClassifiedCategorySchema> schemas = {
    ClassifiedCategory.produtos: ClassifiedCategorySchema(
      category: ClassifiedCategory.produtos,
      headline: 'Eletrônicos, Casa, Música, Ferramentas & Moda',
      accentHex: '#00FFCC',
      subcategories: [
        'Celulares & Informática',
        'Instrumentos Musicais & Áudio PRO',
        'Eletrodomésticos & Casa',
        'Ferramentas, Balanças & Comercial',
        'Esportes, Camping & Lazer',
        'Moda, Calçados & Relógios',
        'Energia Solar & Climatização',
      ],
      specFields: [
        ClassifiedSpecField(
          key: 'marca',
          label: 'Marca',
          fieldType: 'text',
          requiredField: true,
          hint: 'Ex: Apple, Fender, Bosch, Samsung',
        ),
        ClassifiedSpecField(
          key: 'modelo',
          label: 'Modelo',
          fieldType: 'text',
          requiredField: false,
          hint: 'Ex: Stratocaster, S24 Ultra, GSB 18V',
        ),
        ClassifiedSpecField(
          key: 'garantia_meses',
          label: 'Garantia (meses)',
          fieldType: 'number',
          hint: '0 se sem garantia',
        ),
        ClassifiedSpecField(
          key: 'voltagem',
          label: 'Voltagem',
          fieldType: 'select',
          options: ['Bivolt', '110V', '220V', 'Bateria / USB', 'Não se aplica'],
        ),
        ClassifiedSpecField(
          key: 'nota_fiscal',
          label: 'Acompanha Nota Fiscal',
          fieldType: 'bool',
        ),
      ],
      seasonalKeywords: [
        'ar condicionado',
        'ventilador',
        'aquecedor',
        'camping',
        'gerador',
        'solar',
        'bomba',
        'impermeavel',
      ],
    ),
    ClassifiedCategory.servicos: ClassifiedCategorySchema(
      category: ClassifiedCategory.servicos,
      headline: 'Técnicos, Reformas, Aulas, Frete & Consultoria',
      accentHex: '#00B894',
      subcategories: [
        'Manutenção & Refrigeração',
        'Reformas, Elétrica & Hidráulica',
        'Fretes, Mudanças & Entregas',
        'Aulas de Música, Idiomas & Reforço',
        'Design, Desenvolvimento & Marketing',
        'Vistoria Veicular & Consultoria Imobiliária',
      ],
      specFields: [
        ClassifiedSpecField(
          key: 'atendimento_modo',
          label: 'Formato de Atendimento',
          fieldType: 'select',
          requiredField: true,
          options: ['Presencial no Local', 'Oficina / Estúdio', 'Remoto / Online', 'Híbrido'],
        ),
        ClassifiedSpecField(
          key: 'unidade_cobranca',
          label: 'Tipo de Cobrança',
          fieldType: 'select',
          requiredField: true,
          options: ['Por Serviço Fechado', 'Por Hora', 'Por Diária', 'Orçamento Sob Visita'],
        ),
        ClassifiedSpecField(
          key: 'horario_atendimento',
          label: 'Disponibilidade',
          fieldType: 'text',
          hint: 'Ex: Seg a Sáb • 08h às 19h / Plantão 24h',
        ),
        ClassifiedSpecField(
          key: 'emite_nfse',
          label: 'Emite NFS-e / Recibo',
          fieldType: 'bool',
        ),
      ],
      seasonalKeywords: [
        'ar condicionado',
        'telhado',
        'calha',
        'impermeabilizacao',
        'piscina',
        'jardinagem',
        'mudanca',
      ],
    ),
    ClassifiedCategory.veiculos: ClassifiedCategorySchema(
      category: ClassifiedCategory.veiculos,
      headline: 'Carros, Motos, Utilitários, Caminhões & Náutica',
      accentHex: '#FFB800',
      subcategories: [
        'Carros Passeio & SUVs',
        'Motos & Scooters',
        'Picapes & Utilitários',
        'Caminhões & Maquinário',
        'Peças, Rodas & Acessórios',
      ],
      specFields: [
        ClassifiedSpecField(
          key: 'marca_modelo',
          label: 'Marca / Modelo',
          fieldType: 'text',
          requiredField: true,
          hint: 'Ex: Honda Civic Touring, Yamaha MT-07',
        ),
        ClassifiedSpecField(
          key: 'ano_modelo',
          label: 'Ano Modelo',
          fieldType: 'number',
          requiredField: true,
          hint: 'Ex: 2022',
        ),
        ClassifiedSpecField(
          key: 'quilometragem',
          label: 'Quilometragem (km)',
          fieldType: 'number',
          requiredField: true,
          hint: 'Ex: 42500',
        ),
        ClassifiedSpecField(
          key: 'combustivel',
          label: 'Combustível',
          fieldType: 'select',
          options: ['Flex', 'Gasolina', 'Diesel', 'Elétrico', 'Híbrido', 'Etanol'],
        ),
        ClassifiedSpecField(
          key: 'cambio',
          label: 'Câmbio',
          fieldType: 'select',
          options: ['Automático', 'Manual', 'CVT', 'Automatizado'],
        ),
        ClassifiedSpecField(
          key: 'placa_final',
          label: 'Final da Placa',
          fieldType: 'text',
          hint: 'Ex: 7',
        ),
        ClassifiedSpecField(
          key: 'ipva_pago',
          label: 'IPVA & Licenciamento em Dia',
          fieldType: 'bool',
        ),
      ],
      seasonalKeywords: [
        'conversivel',
        'moto',
        '4x4',
        'offroad',
        'jet ski',
        'lancha',
        'pickup',
      ],
    ),
    ClassifiedCategory.imoveis: ClassifiedCategorySchema(
      category: ClassifiedCategory.imoveis,
      headline: 'Venda, Locação, Temporada, Comercial & Terrenos',
      accentHex: '#10B981',
      subcategories: [
        'Apartamentos (Venda)',
        'Casas & Condomínios (Venda)',
        'Aluguel Residencial',
        'Temporada, Chácaras & Sítios',
        'Salas Comerciais & Galpões',
        'Terrenos & Lotes',
      ],
      specFields: [
        ClassifiedSpecField(
          key: 'operacao',
          label: 'Tipo de Negócio',
          fieldType: 'select',
          requiredField: true,
          options: ['Venda', 'Locação Mensal', 'Temporada / Diária', 'Permuta'],
        ),
        ClassifiedSpecField(
          key: 'area_m2',
          label: 'Área Útil (m²)',
          fieldType: 'number',
          requiredField: true,
          hint: 'Ex: 84',
        ),
        ClassifiedSpecField(
          key: 'quartos',
          label: 'Quartos / Salas',
          fieldType: 'number',
          hint: 'Ex: 3',
        ),
        ClassifiedSpecField(
          key: 'vagas_garagem',
          label: 'Vagas de Garagem',
          fieldType: 'number',
          hint: 'Ex: 2',
        ),
        ClassifiedSpecField(
          key: 'condominio_brl',
          label: 'Condomínio (R\$)',
          fieldType: 'number',
          hint: '0 se isento',
        ),
        ClassifiedSpecField(
          key: 'aceita_financiamento',
          label: 'Aceita Financiamento / FGTS',
          fieldType: 'bool',
        ),
      ],
      seasonalKeywords: [
        'chacara',
        'piscina',
        'praia',
        'sitio',
        'varanda',
        'solar',
        'temporada',
      ],
    ),
    ClassifiedCategory.vagasOportunidades: ClassifiedCategorySchema(
      category: ClassifiedCategory.vagasOportunidades,
      headline: 'Empregos CLT/PJ, Freelas, Franquias & Sociedades',
      accentHex: '#FF3366',
      subcategories: [
        'Tecnologia, Dados & Design',
        'Comercial, Vendas & Atendimento',
        'Logística, Frota & Operacional',
        'Saúde, Educação & Serviços',
        'Freelas & Projetos Pontuais',
        'Parcerias, Franquias & Repasse de Ponto',
      ],
      specFields: [
        ClassifiedSpecField(
          key: 'regime_contrato',
          label: 'Regime de Contratação',
          fieldType: 'select',
          requiredField: true,
          options: ['CLT', 'PJ / MEI', 'Freelancer', 'Estágio', 'Parceria / Sociedade'],
        ),
        ClassifiedSpecField(
          key: 'modelo_trabalho',
          label: 'Modelo de Trabalho',
          fieldType: 'select',
          requiredField: true,
          options: ['Presencial', 'Híbrido', '100% Remoto'],
        ),
        ClassifiedSpecField(
          key: 'experiencia_nivel',
          label: 'Nível',
          fieldType: 'select',
          options: ['Júnior / Aprendiz', 'Pleno', 'Sênior', 'Especialista / Liderança'],
        ),
        ClassifiedSpecField(
          key: 'salario_combinar',
          label: 'Remuneração Aberta / Benefícios',
          fieldType: 'bool',
        ),
      ],
      seasonalKeywords: [
        'temporario',
        'evento',
        'verao',
        'entrega',
        'remoto',
      ],
    ),
  };

  static const List<ClassifiedBoostPlanInfo> boostPlans = [
    ClassifiedBoostPlanInfo(
      tier: BoostTier.gratuito,
      badgeLabel: 'Padrão',
      visibilityMultiplierLabel: '1x',
      perks: [
        'Publicação por 30 dias no feed e mapa geolocalizado',
        'Chat em tempo real + propostas diretas com proteção',
        'QR Code compartilhável e geração de ficha PDF',
      ],
    ),
    ClassifiedBoostPlanInfo(
      tier: BoostTier.destaquePrata,
      badgeLabel: 'Prata • 7 dias',
      visibilityMultiplierLabel: '4x',
      perks: [
        'Borda Neon Ciano e prioridade nas buscas locais',
        'Envio automático para Alertas de Busca compatíveis',
        'Relatório de cliques e visualizações por bairro',
      ],
    ),
    ClassifiedBoostPlanInfo(
      tier: BoostTier.topoOuro,
      badgeLabel: 'Ouro • 15 dias',
      visibilityMultiplierLabel: '10x',
      perks: [
        'Fixado no topo da categoria + selo Ouro verificado',
        'Push geolocalizado para compradores num raio de 15 km',
        'Destaque no carrossel de Clima & Sazonalidade',
      ],
    ),
    ClassifiedBoostPlanInfo(
      tier: BoostTier.superVitrineDiamante,
      badgeLabel: 'Diamante • 30 dias',
      visibilityMultiplierLabel: '25x',
      perks: [
        'Posição máxima na Home, Mapa Radar e Vitrines PRO',
        'Campanha multicanal automática + vídeo/áudio em destaque',
        'Prioridade máxima para vistorias e chamadas WebRTC',
      ],
    ),
  ];

  static ClassifiedCategorySchema schemaFor(ClassifiedCategory category) {
    return schemas[category] ?? schemas[ClassifiedCategory.produtos]!;
  }

  static List<String> subcategoriesFor(ClassifiedCategory category) {
    return schemaFor(category).subcategories;
  }

  static List<String> validateListingDraft(ClassifiedListing draft) {
    final errors = <String>[];
    if (draft.title.trim().length < 5) {
      errors.add('Informe um título descritivo com pelo menos 5 caracteres.');
    }
    if (draft.description.trim().length < 15) {
      errors.add('Detalhe o anúncio com pelo menos 15 caracteres.');
    }
    if (draft.priceBrl < 0) {
      errors.add('O preço do anúncio não pode ser negativo.');
    }
    if (draft.location.city.trim().isEmpty) {
      errors.add('Informe a cidade para exibição no radar local.');
    }
    final schema = schemaFor(draft.category);
    for (final spec in schema.specFields) {
      if (!spec.requiredField) continue;
      final value = draft.dynamicSpecs[spec.key];
      if (value == null || value.toString().trim().isEmpty) {
        errors.add('Preencha o campo obrigatório da categoria: ${spec.label}.');
      }
    }
    return errors;
  }
}
