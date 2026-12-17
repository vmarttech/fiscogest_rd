/// Rutas que son destinos directos del menú lateral. Las demás pantallas son
/// secundarias y muestran un retorno a su origen.
const rutasPrincipalesApp = <String>{
  '/',
  '/ventas/cobro',
  '/creditos',
  '/compras',
  '/inventario',
  '/clientes',
  '/proveedores',
  '/sales',
  '/reports',
  '/configuracion',
  '/kardex',
  '/categorias',
  '/marcas',
  '/unidades',
  '/presentaciones',
  '/lista-ajustes',
  '/inventario-fisico',
  '/almacenes',
  '/compras/rapida',
  '/gastos',
  '/login',
  '/setup-cuenta',
  '/transferencias/registrar',
  '/ofertas-disponibles',
  '/contabilidad',
  '/nomina',
  '/ventas/cotizaciones/nueva',
  '/ventas/fios',
};

bool esRutaPrincipalApp(String path) => rutasPrincipalesApp.contains(path);
