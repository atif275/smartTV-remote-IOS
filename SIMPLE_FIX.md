# Simple Fix for Certificate Issue

If you're encountering the following error:

```
SecPKCS12Import status: -25293
Failed to load cert.p12 with password: 1234
Error: Remote: Certificate Error: secPKCS12Import is not success
```

Here's a simple approach to fix it:

## 1. Fix Duplicate Certificate Files

Make sure you only have one set of certificate files in your project:
- Keep only the files in `Demo/Demo/Demo/`
- Remove any duplicate files from other locations

## 2. Clean the Build Folder

In Xcode:
- Select Product > Clean Build Folder (or press Shift+Command+K)
- Build and run the app again

## 3. Check Xcode Project Settings

Make sure the certificate files are properly included in your Xcode project:
- In Xcode, select your project in the Project Navigator
- Select the Demo target
- Go to the "Build Phases" tab
- Expand the "Copy Bundle Resources" section
- Make sure cert.der and cert.p12 appear only once in the list

## 4. Regenerate Certificates (if needed)

If the above steps don't work, you might need to regenerate the certificates:

```bash
# Generate a new private key
openssl genrsa -out cert.key 2048

# Generate a certificate signing request
openssl req -new -key cert.key -out cert.csr -subj "/CN=AndroidTVRemote/O=Demo/C=US"

# Generate a self-signed certificate
openssl x509 -req -days 365 -in cert.csr -signkey cert.key -out cert.der -outform DER

# Create PKCS12 file with password "1234"
openssl pkcs12 -export -out cert.p12 -inkey cert.key -in cert.der -inform DER -password pass:1234

# Copy the certificates to the app
cp cert.der Demo/Demo/Demo/
cp cert.p12 Demo/Demo/Demo/
```

Then clean and rebuild the app. 