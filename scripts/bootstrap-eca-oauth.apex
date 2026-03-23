/**
 * bootstrap-eca-oauth.apex
 *
 * Creates OAuth settings for an External Client App on the current org.
 * Run as anonymous Apex via: sf apex run --file scripts/bootstrap-eca-oauth.apex --target-org <org>
 *
 * This script uses the Metadata API SOAP endpoint (upsertMetadata) to create:
 *   - ExtlClntAppOauthSettings (OAuth scopes, label)
 *   - ExtlClntAppGlobalOauthSettings (OAuth consumer, callback URL, security)
 *   - ExtlClntAppConfigurablePolicies (enable OAuth plugin)
 *
 * Prerequisites:
 *   - ExternalClientApplication must already exist on the org
 *   - Remote Site Setting for the org's own domain (created by this script)
 *
 * Based on: https://github.com/jfwberg/lightweight-soap-util/blob/main/examples/15-create-eca-to-home-org.apex
 */

// ============ CONFIGURATION ============
String appName  = 'AuthorizedTrader';
String appLabel = 'Authorized Trader';
String scopes   = 'Api, RefreshToken';
// =======================================

String orgDomainUrl = URL.getOrgDomainUrl().toExternalForm();
String sessionId    = UserInfo.getSessionId();
String metadataUrl  = orgDomainUrl + '/services/Soap/m/64.0';

// Helper method to build SOAP envelope for upsertMetadata
String buildSoapEnvelope(String metadataXml) {
    return '<?xml version="1.0" encoding="UTF-8"?>'
        + '<soapenv:Envelope xmlns:soapenv="http://schemas.xmlsoap.org/soap/envelope/" '
        + 'xmlns:mdt="http://soap.sforce.com/2006/04/metadata">'
        + '<soapenv:Header>'
        + '<mdt:SessionHeader><mdt:sessionId>' + sessionId + '</mdt:sessionId></mdt:SessionHeader>'
        + '</soapenv:Header>'
        + '<soapenv:Body>'
        + '<mdt:upsertMetadata>'
        + metadataXml
        + '</mdt:upsertMetadata>'
        + '</soapenv:Body>'
        + '</soapenv:Envelope>';
}

// Helper to make SOAP callout
String callMetadataApi(String soapBody) {
    HttpRequest req = new HttpRequest();
    req.setEndpoint(metadataUrl);
    req.setMethod('POST');
    req.setHeader('Content-Type', 'text/xml;charset=UTF-8');
    req.setHeader('SOAPAction', '""');
    req.setTimeout(120000);
    req.setBody(soapBody);

    Http http = new Http();
    HttpResponse res = http.send(req);

    if (res.getStatusCode() != 200) {
        System.debug('ERROR: ' + res.getStatusCode() + ' ' + res.getBody());
    }
    return res.getBody();
}

// Step 1: Create Remote Site Setting for the org's own domain (required for callout)
System.debug('==> Creating Remote Site Setting...');
try {
    String rssMdt = '<mdt:metadata xsi:type="mdt:RemoteSiteSetting" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">'
        + '<mdt:fullName>' + appName + '_Bootstrap</mdt:fullName>'
        + '<mdt:description>Temporary remote site for ECA OAuth bootstrap</mdt:description>'
        + '<mdt:disableProtocolSecurity>false</mdt:disableProtocolSecurity>'
        + '<mdt:isActive>true</mdt:isActive>'
        + '<mdt:url>' + orgDomainUrl + '</mdt:url>'
        + '</mdt:metadata>';

    String result = callMetadataApi(buildSoapEnvelope(rssMdt));
    System.debug('Remote Site Setting: ' + (result.contains('true') ? 'OK' : result));
} catch (Exception e) {
    System.debug('Remote Site Setting error (may already exist): ' + e.getMessage());
}

// Step 2: Create ExtlClntAppOauthSettings
System.debug('==> Creating OAuth Settings...');
try {
    String oauthMdt = '<mdt:metadata xsi:type="mdt:ExtlClntAppOauthSettings" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">'
        + '<mdt:fullName>' + appName + '_oauth</mdt:fullName>'
        + '<mdt:label>' + appName + '_oauth</mdt:label>'
        + '<mdt:commaSeparatedOauthScopes>' + scopes + '</mdt:commaSeparatedOauthScopes>'
        + '<mdt:externalClientApplication>' + appName + '</mdt:externalClientApplication>'
        + '<mdt:isFirstPartyAppEnabled>false</mdt:isFirstPartyAppEnabled>'
        + '</mdt:metadata>';

    String result = callMetadataApi(buildSoapEnvelope(oauthMdt));
    System.debug('OAuth Settings: ' + (result.contains('true') ? 'OK' : result));
} catch (Exception e) {
    System.debug('OAuth Settings error: ' + e.getMessage());
}

// Step 3: Create ExtlClntAppGlobalOauthSettings (the OAuth consumer)
System.debug('==> Creating Global OAuth Settings (OAuth consumer)...');
try {
    String globalMdt = '<mdt:metadata xsi:type="mdt:ExtlClntAppGlobalOauthSettings" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">'
        + '<mdt:fullName>' + appName + '_glbloauth</mdt:fullName>'
        + '<mdt:label>' + appName + '_glbloauth</mdt:label>'
        + '<mdt:callbackUrl>' + orgDomainUrl + '/services/oauth2/callback</mdt:callbackUrl>'
        + '<mdt:externalClientApplication>' + appName + '</mdt:externalClientApplication>'
        + '<mdt:isClientCredentialsFlowEnabled>false</mdt:isClientCredentialsFlowEnabled>'
        + '<mdt:isCodeCredFlowEnabled>false</mdt:isCodeCredFlowEnabled>'
        + '<mdt:isCodeCredPostOnly>false</mdt:isCodeCredPostOnly>'
        + '<mdt:isConsumerSecretOptional>false</mdt:isConsumerSecretOptional>'
        + '<mdt:isDeviceFlowEnabled>false</mdt:isDeviceFlowEnabled>'
        + '<mdt:isIntrospectAllTokens>false</mdt:isIntrospectAllTokens>'
        + '<mdt:isPkceRequired>true</mdt:isPkceRequired>'
        + '<mdt:isRefreshTokenRotationEnabled>false</mdt:isRefreshTokenRotationEnabled>'
        + '<mdt:isSecretRequiredForRefreshToken>true</mdt:isSecretRequiredForRefreshToken>'
        + '<mdt:isSecretRequiredForTokenExchange>true</mdt:isSecretRequiredForTokenExchange>'
        + '<mdt:isTokenExchangeEnabled>false</mdt:isTokenExchangeEnabled>'
        + '<mdt:shouldRotateConsumerKey>false</mdt:shouldRotateConsumerKey>'
        + '<mdt:shouldRotateConsumerSecret>false</mdt:shouldRotateConsumerSecret>'
        + '</mdt:metadata>';

    String result = callMetadataApi(buildSoapEnvelope(globalMdt));
    System.debug('Global OAuth Settings: ' + (result.contains('true') ? 'OK' : result));
} catch (Exception e) {
    System.debug('Global OAuth Settings error: ' + e.getMessage());
}

// Step 4: Create ExtlClntAppConfigurablePolicies (enable OAuth plugin)
System.debug('==> Creating Configurable Policies...');
try {
    String plcyMdt = '<mdt:metadata xsi:type="mdt:ExtlClntAppConfigurablePolicies" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">'
        + '<mdt:fullName>' + appName + '_defaultPolicy</mdt:fullName>'
        + '<mdt:label>' + appName + '_defaultPolicy</mdt:label>'
        + '<mdt:externalClientApplication>' + appName + '</mdt:externalClientApplication>'
        + '<mdt:isEnabled>true</mdt:isEnabled>'
        + '<mdt:isOauthPluginEnabled>true</mdt:isOauthPluginEnabled>'
        + '</mdt:metadata>';

    String result = callMetadataApi(buildSoapEnvelope(plcyMdt));
    System.debug('Configurable Policies: ' + (result.contains('true') ? 'OK' : result));
} catch (Exception e) {
    System.debug('Configurable Policies error: ' + e.getMessage());
}

System.debug('==> ECA OAuth bootstrap complete for ' + appName);
