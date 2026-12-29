# Service Visits

App para visitas de servicio en obra. Junta las fotos y la nota de cada punto en el momento de tomarlas y entrega un PDF listo para enviar.

## Compilar

Cada cambio en `main` o en una rama `refactor/` se analiza, se prueba y se compila en GitHub Actions. El APK queda en la ejecución, como `service-visits-apk`.

En un equipo con Flutter 3.35:

```
flutter pub get
flutter test
flutter run
```

La app no lleva claves. No se agrega ningún `.env`.
