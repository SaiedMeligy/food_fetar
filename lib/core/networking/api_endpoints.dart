class ApiEndpoints {
  static const String baseUrl = "https://one.motorssooq.com/api";
  static const String login = "/login";
  static const String register = "/register";
  static const String logout = "/logout";
  static const String profile = "/profile";
  static const String restaurants = "/restaurants";
  static String restaurantMenu(int id) => "/restaurants/$id/menu";
  
  static const String orders = "/orders";
  static String orderItems(int orderId) => "/orders/$orderId/items";
  static String orderItemAction(int orderId, int itemId) => "/orders/$orderId/items/$itemId";
  static String orderDetails(int orderId) => "/orders/$orderId";
}
