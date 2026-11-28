import 'studio_models.dart';

// Petites fabriques de calques partagées par tous les modèles (positions en mm).

StudioLayer kText(String text, double x, double y, double w, double h,
        {String font = 'Poppins',
        double size = 6,
        String color = 'i',
        bool bold = false,
        int align = 0,
        String? tag,
        String? auto,
        int? month,
        int? year,
        bool upper = false,
        double spacing = 0,
        String? bg,
        double radius = 0,
        double valign = 0,
        bool shadow = false,
        bool italic = false,
        double lineHeight = 1.15,
        String stroke = 'none',
        double strokeWidth = 0,
        double rot = 0}) =>
    StudioLayer(
      type: LayerType.text,
      italic: italic,
      lineHeight: lineHeight,
      stroke: stroke,
      strokeWidth: strokeWidth,
      rotation: rot,
      x: x,
      y: y,
      w: w,
      h: h,
      text: text,
      font: font,
      fontSize: size,
      fill: color,
      bold: bold,
      align: align,
      tag: tag,
      upper: upper,
      letterSpacing: spacing,
      radius: radius,
      shadow: shadow,
      props: {
        if (auto != null) 'auto': auto,
        if (month != null) 'month': month,
        if (year != null) 'year': year,
        if (bg != null) 'bg': bg,
        if (bg != null) 'pad': 2.0,
        if (valign != 0) 'valign': valign,
      },
    );

StudioLayer kBox(double x, double y, double w, double h,
        {String fill = 'p', double radius = 0, String? tag, double rot = 0, double opacity = 1, String? gradient, double gAngle = 90, bool oval = false, String stroke = 'none', double strokeWidth = 0}) =>
    StudioLayer(
      type: oval ? LayerType.ellipse : LayerType.rect,
      x: x,
      y: y,
      w: w,
      h: h,
      fill: fill,
      radius: radius,
      tag: tag,
      rotation: rot,
      opacity: opacity,
      stroke: stroke,
      strokeWidth: strokeWidth,
      props: {if (gradient != null) 'gradient': gradient, if (gradient != null) 'gAngle': gAngle},
    );

StudioLayer kPat(String kind, double x, double y, double w, double h,
        {double size = 12, String bg = 'none', String c1 = 'p', String c2 = 's', String c3 = 'a', String? tag, double radius = 0, double opacity = 1, double rot = 0}) =>
    StudioLayer(
      type: LayerType.pattern,
      rotation: rot,
      x: x,
      y: y,
      w: w,
      h: h,
      fill: bg,
      tag: tag,
      radius: radius,
      opacity: opacity,
      props: {'kind': kind, 'size': size, 'c1': c1, 'c2': c2, 'c3': c3},
    );

StudioLayer kImg(double x, double y, double w, double h,
        {String tag = 'photo', double radius = 0, bool circle = false, String hint = 'Touchez pour ajouter une photo', String fit = 'cover', String stroke = 'none', double strokeWidth = 0, double rot = 0}) =>
    StudioLayer(
      type: LayerType.image,
      rotation: rot,
      x: x,
      y: y,
      w: w,
      h: h,
      tag: tag,
      radius: radius,
      fit: fit,
      stroke: stroke,
      strokeWidth: strokeWidth,
      props: {'hint': hint, if (circle) 'shape': 'circle'},
    );

StudioLayer kIco(String icon, double x, double y, double size, {String color = 'p', String? bg, String? tag}) => StudioLayer(
      type: LayerType.icon,
      x: x,
      y: y,
      w: size,
      h: size,
      fill: color,
      tag: tag,
      props: {'icon': icon, if (bg != null) 'bg': bg},
    );


/// QR code (le texte est le contenu : numéro, lien, WhatsApp…).
StudioLayer kQr(String data, double x, double y, double size, {String color = 'i', String bg = 'w', String? tag}) => StudioLayer(
      type: LayerType.qr,
      x: x,
      y: y,
      w: size,
      h: size,
      text: data,
      fill: color,
      tag: tag,
      props: {'bg': bg},
    );

/// Code-barres EAN-13 (12 ou 13 chiffres).
StudioLayer kBarcode(String digits, double x, double y, double w, double h, {String color = 'i', String bg = 'w', String? tag}) =>
    StudioLayer(
      type: LayerType.barcode,
      x: x,
      y: y,
      w: w,
      h: h,
      text: digits,
      fill: color,
      tag: tag,
      props: {'bg': bg},
    );
