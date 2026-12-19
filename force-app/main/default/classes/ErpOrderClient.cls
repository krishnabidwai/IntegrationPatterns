/**
 * Sends one CRM Order to the ERP Salesforce org as a standard Account + Order.
 *
 * Uses the ERP org's Composite API so both records are created in one call:
 *   POST callout:ERP_Org/services/data/v62.0/composite
 *
 * Reused by the other integration patterns in this demo.
 */
public with sharing class ErpOrderClient {

    private static final String API = '/services/data/v62.0';

    public class Result {
        public Id      orderId;
        public Boolean success = false;
        public String  erpOrderId;
        public String  message;
    }

    public static Result sendOrder(Order o) {
        Result result = new Result();
        result.orderId = o.Id;

        Map<String, Object> payload = new Map<String, Object>{
            'allOrNone' => true,
            'compositeRequest' => new List<Object>{
                new Map<String, Object>{
                    'method'      => 'POST',
                    'url'         => API + '/sobjects/Account',
                    'referenceId' => 'erpAccount',
                    'body'        => new Map<String, Object>{ 'Name' => o.Account.Name }
                },
                new Map<String, Object>{
                    'method'      => 'POST',
                    'url'         => API + '/sobjects/Order',
                    'referenceId' => 'erpOrder',
                    'body'        => new Map<String, Object>{
                        'AccountId'     => '@{erpAccount.id}',
                        'Name'          => 'CRM ' + o.OrderNumber,
                        'EffectiveDate' => o.EffectiveDate,
                        'Status'        => 'Draft',
                        'Description'   => 'From CRM order ' + o.OrderNumber + ' (' + o.Id + ')'
                    }
                }
            }
        };

        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:ERP_Org' + API + '/composite');
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setBody(JSON.serialize(payload));

        try {
            HttpResponse res = new Http().send(req);
            if (res.getStatusCode() != 200) {
                result.message = 'HTTP ' + res.getStatusCode() + ': ' + res.getBody();
                return result;
            }
            Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
            for (Object item : (List<Object>) body.get('compositeResponse')) {
                Map<String, Object> sub = (Map<String, Object>) item;
                Integer status = (Integer) sub.get('httpStatusCode');
                if (status >= 300) {
                    result.message = JSON.serialize(sub.get('body'));
                    return result;
                }
                if ((String) sub.get('referenceId') == 'erpOrder') {
                    result.erpOrderId = (String) ((Map<String, Object>) sub.get('body')).get('id');
                }
            }
            result.success = true;
            result.message = 'Created ERP order ' + result.erpOrderId;
        } catch (Exception e) {
            result.message = e.getMessage();
        }
        return result;
    }
}
