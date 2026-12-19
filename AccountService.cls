public with sharing class AccountService {
    public static List<Account> getAccountsByName(String name) {
        if (String.isBlank(name)) {
            return new List<Account>();
        }

        String searchTerm = '%' + String.escapeSingleQuotes(name.trim()) + '%';
        return [
            SELECT Id, Name
            FROM Account
            WHERE Name LIKE :searchTerm
            WITH SECURITY_ENFORCED
            ORDER BY Name
        ];
    }
}
