import 'package:flutter/material.dart';
import '../data/repository.dart';
import '../models/models.dart';
import '../widgets/premium.dart';
import 'other_screens.dart';

/// Navegación libre sin cuenta (modelo LuxuryEstate): Explorar, fichas
/// y recorrido virtual se ven sin registrarse. El registro/login solo
/// aparece cuando la persona intenta una acción que lo requiere
/// (publicar, guardar favorito, agendar cita o contactar), y al
/// terminar regresa a esa misma acción.
///
/// Devuelve true si ya hay sesión (o se acaba de crear) para que la
/// acción continúe; false si la persona canceló el registro.
Future<bool> ensureAccount(
  BuildContext context,
  BunkerdwellRepository repo, {
  required String reason,
  AccountType? suggestedType,
}) async {
  if (repo.user != null) return true;
  final ok = await Navigator.of(context).push<bool>(
    PremiumPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('TU CUENTA')),
        body: ProfileScreen(
          repo: repo,
          initialAccountType: suggestedType,
          reason: reason,
          onAuthenticated: () => Navigator.of(context).pop(true),
        ),
      ),
    ),
  );
  return ok == true && repo.user != null;
}
