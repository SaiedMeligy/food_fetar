class ApiEndpoints {
  static const String baseUrl = "https://one.motorssooq.com/api";
  static const String login = "/login";
  static const String register = "/register";
  static const String logout = "/logout";
  static const String profile = "/profile";
  static const String restaurants = "/restaurants";
  static String restaurant(int id) => "/restaurants/$id";
  static String restaurantMenu(int id) => "/restaurants/$id/menu";

  static const String menuAdd = "/menu/add";
  static const String menuUpdate = "/menu/update";
  static const String menuDelete = "/menu/delete";
  static String menu(int id) => "/menu/$id";
  
  static const String orders = "/orders";
  static String order(int id) => "/orders/$id";
  static const String orderAddItem = "/orders/add/item";
  static const String orderUpdateItem = "/orders/update/item";
  static const String orderEditItem = "/orders/edit/item";
  static const String orderDeleteItem = "/orders/delete/item";
  static const String orderBulk = "/orders/bulk";
}
