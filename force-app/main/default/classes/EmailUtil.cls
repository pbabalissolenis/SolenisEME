public with sharing class EmailUtil {
    public static List<String> extractEmails(String input) {
        List<String> out = new List<String>();
        if (String.isBlank(input)) return out;
        String cleaned = input.replace('<',' ').replace('>',' ');
        for (String token : cleaned.split('[,;\\s]+')) {
            if (token != null && token.contains('@') && token.contains('.')) out.add(token.trim().toLowerCase());
        }
        return out;
    }
}