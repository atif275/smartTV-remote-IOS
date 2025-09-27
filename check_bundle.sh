#!/bin/bash

echo "=== Checking Certificate Files ==="
echo ""

echo "1. Certificate files in Demo/Demo/Demo:"
ls -la Demo/Demo/Demo/cert*

echo ""
echo "2. Verifying cert.p12 with password '1234':"
openssl pkcs12 -info -in Demo/Demo/Demo/cert.p12 -passin pass:1234 -noout

echo ""
echo "3. Verifying cert_nopass.p12 without password:"
openssl pkcs12 -info -in Demo/Demo/Demo/cert_nopass.p12 -passin pass: -noout

echo ""
echo "=== Next Steps ==="
echo "1. Make sure all certificate files are properly included in your Xcode project:"
echo "   - In Xcode, select your project in the Project Navigator"
echo "   - Select the Demo target"
echo "   - Go to the 'Build Phases' tab"
echo "   - Expand the 'Copy Bundle Resources' section"
echo "   - Make sure cert.der, cert.p12, and cert_nopass.p12 are listed"
echo "   - If they're not listed, click the '+' button and add them"
echo ""
echo "2. Clean the build folder in Xcode:"
echo "   - Select Product > Clean Build Folder (or press Shift+Command+K)"
echo ""
echo "3. Build and run the app again" 