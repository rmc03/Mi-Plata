/// Cómo está el dinero total, de peor a mejor. De aquí salen la carita del
/// Resumen y la frase diaria.
enum Mood {
  /// Menos de −3,000 CUP.
  bad([
    ('Qué valentía', 'Gastar lo que no tienes también requiere talento.'),
    ('Todo bien, ¿no?', 'Tus cuentas opinan lo contrario.'),
    ('Un detallito', 'Los números están muy rojos. Pero tú a lo tuyo.'),
    ('Sin presión', 'La plata no va a volver sola, aunque le pongas fe.'),
    ('Buenas noticias', 'Más abajo cuesta llegar. Casi.'),
    ('Tranquilidad', 'Ya no hay que pensar en qué gastar: no hay con qué.'),
    ('Una pregunta', '¿El antojo de hoy también lo paga la fe?'),
  ]),

  /// De −3,000 CUP hasta cero.
  low([
    ('Casi, casi', 'Faltó poquito para no quedar debiendo. Otro día será.'),
    ('Nada grave', 'Estar en rojo es temporal. Si haces algo, claro.'),
    ('Qué estilo', 'Vivir un poquito por encima de tus posibilidades.'),
    ('Un recordatorio', 'El menos delante del número no es decoración.'),
    ('Tú puedes', 'Cerrar la cartera también es hacer ejercicio.'),
    ('Dato curioso', 'Cero sigue siendo más de lo que tienes.'),
    ('Con cariño', 'Mirar la vidriera sigue siendo gratis.'),
  ]),

  /// De cero a 10,000 CUP.
  neutral([
    ('Ahí vamos', 'Alcanza para seguir. Para celebrar, todavía no.'),
    ('Sin novedad', 'Tu dinero está de lo más discreto.'),
    ('Confiamos en ti', 'Con eso se llega a fin de mes… de alguno.'),
    ('Qué emoción', 'Tienes justo para pensarlo dos veces.'),
    ('Consejo gratis', 'Lo único gratis de hoy. Aprovéchalo.'),
    ('Poco a poco', 'Muy poco a poco. Poquísimo.'),
    ('Ojo', 'Una merienda en la calle y cambiamos de tono.'),
  ]),

  /// Más de 10,000 CUP.
  happy([
    ('Mira tú', 'Hay dinero guardado. Vamos a ver cuánto dura.'),
    ('Felicidades', 'Por ahora. El agro también vio la noticia.'),
    ('Vas bien', 'No lo arruines este fin de semana.'),
    ('Qué sorpresa', 'Resulta que sí sabías guardar.'),
    ('Con calma', 'Que haya plata no significa que haya que pasearla.'),
    ('Buen ritmo', 'Tu yo de la semana pasada no se lo cree.'),
    ('Atención', 'Alguien cerca ya está pensando en pedirte prestado.'),
  ]),

  /// Más de 50,000 CUP.
  great([
    ('Cuánta prosperidad', 'Y sin invitar a nada. Interesante.'),
    ('Qué nivel', 'Disimula, que se te nota en la cara.'),
    ('Impresionante', '¿Seguro que anotaste todos los gastos?'),
    ('Muy bien', 'A este paso vas a tener que aprender a decir que no.'),
    ('Vas con holgura', 'Por hoy. Mañana abre la mipyme.'),
    ('Ahorrar te sienta', 'Quién lo diría.'),
    ('Dato de hoy', 'Con ese dinero se puede hacer algo serio. O pizzas.'),
  ]),

  /// Más de 100,000 CUP.
  top([
    ('Su majestad', 'La plata está de maravilla. ¿Te acuerdas de nosotros?'),
    ('Nivel leyenda', 'Tanto dinero y tú leyendo notificaciones.'),
    ('Qué humildad', 'Seguir usando la app siendo quien eres.'),
    ('Cuidado', 'Los primos ya huelen estas cifras.'),
    ('Récord', 'Ahora lo difícil: que siga ahí el mes que viene.'),
    ('Sin comentarios', 'Bueno, uno: guarda para cuando no sea así.'),
    ('Aviso', 'Con esas cifras, el «no tengo» ya no te lo cree nadie.'),
  ]);

  const Mood(this.phrases);

  final List<(String, String)> phrases;

  /// Según el dinero total en centavos de CUP.
  static Mood of(int cents) {
    if (cents > 100000_00) return top;
    if (cents > 50000_00) return great;
    if (cents > 10000_00) return happy;
    if (cents >= 0) return neutral;
    if (cents >= -3000_00) return low;
    return bad;
  }

  /// Una distinta cada día, en orden.
  (String, String) phraseFor(DateTime date) {
    final day = DateTime.utc(date.year, date.month, date.day);
    return phrases[day.millisecondsSinceEpoch ~/ 86400000 % phrases.length];
  }
}
