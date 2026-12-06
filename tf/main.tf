resource "aws_s3_bucket" "notes" {
  bucket = "cloudnotes-data"
  acl    = "public-read"   # DEFAUT : lisible par tout Internet
}
