# Terraform AWS Infrastructure Example
# 構築構成：VPC、EC2、ALB、Route53（個人学習環境用）
# 構築内容概要：
# - VPC + 2AZ構成（Public/Private）
# - ALB + EC2(2台) 構成
# - NAT Gateway, IGW, Route53, SecurityGroup含む

provider "aws" {
	#東京リージョン
	region = "ap-northeast-1"
}

#VPC
resource "aws_vpc" "Terra_VPC"{
	cidr_block="10.0.0.0/16"
	tags={
		Name="aws_VPC"
		}
}

#インターネットゲートウェイ
resource "aws_internet_gateway" "Terra_IGW"{
	#どのVPCに関連しているのかを指定
	vpc_id=aws_vpc.Terra_VPC.id
	tags={
		Name="aws_IGW"
		}
}

#pubルートテーブル
resource "aws_route_table" "Terra_Pub_RouteTable"{
	#どのVPCに関連しているのかを指定
	#他サービスの呼び出し方は原則、サービス名.Terraform上の名前.id
	vpc_id=aws_vpc.Terra_VPC.id
	route{
		cidr_block="0.0.0.0/0"
		gateway_id = aws_internet_gateway.Terra_IGW.id
	}
	tags={
		Name="aws_Pub_RouteTable"
		}
}

#priルートテーブル
resource "aws_route_table" "Terra_Pri_RouteTable"{
	#どのVPCに関連しているのかを指定
	#他サービスの呼び出し方は原則、サービス名.Terraform上の名前.id
	vpc_id=aws_vpc.Terra_VPC.id
	tags={
		Name="aws_Pri_RouteTable"
		}
}

#Publicサブネット-1a
resource "aws_subnet" "Terra_Pub_Subnet"{
	vpc_id=aws_vpc.Terra_VPC.id
	cidr_block="10.0.1.0/24"
	availability_zone = "ap-northeast-1a"
	map_public_ip_on_launch = true 
	tags={
		Name="aws_Pub_Subnet"
		}
}

#Privateサブネット-1a
resource "aws_subnet" "Terra_Pri_Subnet"{
	vpc_id=aws_vpc.Terra_VPC.id
	cidr_block="10.0.2.0/24"
	availability_zone = "ap-northeast-1a"
	tags={
		Name="aws_Pri_Subnet"
		}

}

#Publicサブネット-1c
resource "aws_subnet" "Terra_Pub_Subnet2"{
	vpc_id=aws_vpc.Terra_VPC.id
	cidr_block="10.0.3.0/24"
	availability_zone = "ap-northeast-1c"
	map_public_ip_on_launch = true 
	tags={
		Name="aws_Pub_Subnet2"
		}
}

#Privateサブネット-1c
resource "aws_subnet" "Terra_Pri_Subnet2"{
	vpc_id=aws_vpc.Terra_VPC.id
	cidr_block="10.0.4.0/24"
	availability_zone = "ap-northeast-1c"
	tags={
		Name="aws_Pri_Subnet2"
		}

}

#pubルートテーブルとPublicサブネット1aを関連付け
resource "aws_route_table_association" "attatch_pub_1a"{
	subnet_id = aws_subnet.Terra_Pub_Subnet.id
	route_table_id = aws_route_table.Terra_Pub_RouteTable.id
}

#pubルートテーブルとPublicサブネット1aを関連付け
resource "aws_route_table_association" "attatch_pub_1c"{
	subnet_id = aws_subnet.Terra_Pub_Subnet2.id
	route_table_id = aws_route_table.Terra_Pub_RouteTable.id
}

#ルートテーブルとPrivateサブネット1aを関連付け
resource "aws_route_table_association" "attatch_pri_1a"{
	subnet_id = aws_subnet.Terra_Pri_Subnet.id
	route_table_id = aws_route_table.Terra_Pri_RouteTable.id
}

#ルートテーブルとPrivateサブネット1cを関連付け
resource "aws_route_table_association" "attatch_pri_1c"{
	subnet_id = aws_subnet.Terra_Pri_Subnet2.id
	route_table_id = aws_route_table.Terra_Pri_RouteTable.id
}

#ALBのセキュリティグループを作成
resource "aws_security_group" "Terra_ALB_SG" {
  name   = "aws_ALB_SG"
  vpc_id = aws_vpc.Terra_VPC.id

  #インバウンドルール
  #HTTPをすべて許可
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  #アウトバウンドルール
  #レスポンスをすべて許可。デフォルト
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "aws_ALB_SG" }
}

#ALB作成
#ALBのnameには小文字のみ指定可能
resource "aws_lb" "Terra_ALB" {
	name               = "aws-alb"
  	#パブリック用（インターネット用）＝false
  	#プライベート用＝true
  	internal           = false
  	#ELBの種類を指定（ALB、NLB等）
  	load_balancer_type = "application"
  	#ALBにアタッチするセキュリティグループを指定
  	#原則ALB用のセキュリティグループを作成して指定
  	security_groups    = [aws_security_group.Terra_ALB_SG.id]
  	#関連するサブネットを指定
  	subnets            = [
    	aws_subnet.Terra_Pub_Subnet.id,
    	aws_subnet.Terra_Pub_Subnet2.id
  	]
	#AWS上のタグ
	tags = {
		Name = "aws_ALB"
	}
}

#ALBのターゲットグループを作成
resource "aws_lb_target_group" "Terra_TG" {
  name     = "aws-tg"
  port     = 8080
  protocol = "HTTP"
  vpc_id   = aws_vpc.Terra_VPC.id

  health_check {
    path                = "/"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }

  tags = { Name = "aws_TG" }
}

#ALBにターゲットグループ（EC2①）をアタッチ
resource "aws_lb_target_group_attachment" "attach_ec2_1a" {
  target_group_arn = aws_lb_target_group.Terra_TG.arn
  target_id        = aws_instance.Terra_EC2_1a.id
  port             = 8080
}

#ALBにターゲットグループ（EC2②）をアタッチ
resource "aws_lb_target_group_attachment" "attach_ec2_1c" {
  target_group_arn = aws_lb_target_group.Terra_TG.arn
  target_id        = aws_instance.Terra_EC2_1c.id
  port             = 8080
}

#ALBへのリクエスト処理
resource "aws_lb_listener" "Terra_Listener" {
	#同リスナーの所属するALBを指定
	load_balancer_arn = aws_lb.Terra_ALB.arn
	#ALBがHTTPリクエストに対して動作
	port              = "80"
	protocol          = "HTTP"
	#デフォルトの挙動を指定。以下のターゲットにリクエスト送信
	default_action {
		type             = "forward"
		target_group_arn = aws_lb_target_group.Terra_TG.arn
	}
}

#priサーバー用セキュリティグループ
#セキュリティグループはEC2で指定する必要があるのでterraform上は必ず先に作る
resource "aws_security_group" "Terra_SG" {
	name   = "aws_SG"
  	vpc_id = aws_vpc.Terra_VPC.id
	#インバウンドルール
	#自分以外からのSSH接続を禁止
	ingress {
		from_port   = 22
		to_port     = 22
		protocol    = "tcp"
		security_groups = [aws_security_group.Terra_HUMIDAI_SG.id]
	}

	#インバウンドルール
	#HTTPリクエストはALBからのみ許可
	ingress {
		from_port   = 8080
		to_port     = 8080
		protocol    = "tcp"
		security_groups = [aws_security_group.Terra_ALB_SG.id]
	}

	#アウトバウンドルール
	#すべてのHTTPアクセスへのレスポンスを許可
	egress {
		from_port   = 0
		to_port     = 0
		protocol    = "-1"
		cidr_blocks = ["0.0.0.0/0"]
	}
	tags = { 
		Name = "aws_SG"
	}

	depends_on = [aws_security_group.Terra_HUMIDAI_SG]
}

#EC2（1a）
resource "aws_instance" "Terra_EC2_1a" {
	ami                    = data.aws_ami.Terra_AMI.id
  	instance_type          = "t3.micro"
  	subnet_id              = aws_subnet.Terra_Pri_Subnet.id
  	vpc_security_group_ids = [aws_security_group.Terra_SG.id]
	key_name               = "AWS_AND_TERRA_SSHKEY"
  	associate_public_ip_address = false
	private_ip    = "10.0.2.190"

  	tags = { Name = "aws_EC2_1a" }
}

#EC2（1c）
resource "aws_instance" "Terra_EC2_1c" {
	ami                    = data.aws_ami.Terra_AMI.id
	instance_type          = "t3.micro"
	subnet_id              = aws_subnet.Terra_Pri_Subnet2.id
	vpc_security_group_ids = [aws_security_group.Terra_SG.id]
	associate_public_ip_address = false
	private_ip    = "10.0.4.191"
	
	tags = { Name = "aws_EC2_1c" }
}

#AMI
data "aws_ami" "Terra_AMI" {
	#一番新しいAMIを指定したい場合、true
	most_recent = true
	#AMIの所有者・提供元を指定
	owners      = ["amazon"]
	#filterブロック
	#どのようなAMIを探すかを指定
	filter {
		#コンソール上の名前を指定
		name   = "name"
		#コンソール上の名前欄をワイルドカードで検索
		#Amazon Linux 2023の名前パターン
		values = ["al2023-ami-*-x86_64"]
	}
	filter {
		#x86_64用（Intel/AMD 64bit）のAMIだけを選択
    	name   = "architecture"
    	values = ["x86_64"]
  	}
}

#EIP作成
resource "aws_eip" "Terra_eip" {
	domain = "vpc"
	#紐づけたいEC2を指定
	instance = aws_instance.Terra_HUMIDAI.id
	#使用するEC2を先に作成する指示
	depends_on = [aws_instance.Terra_HUMIDAI]
}

#踏み台用のセキュリティグループを作成
#セキュリティグループはEC2で指定する必要があるのでterraform上は必ず先に作る
resource "aws_security_group" "Terra_HUMIDAI_SG" {
	name   = "aws_HUMIDAI_SG"
	vpc_id = aws_vpc.Terra_VPC.id

	#インバウンドルール
	#自分のIPからのみSSHを許可
	ingress {
		from_port   = 22
		to_port     = 22
		protocol    = "tcp"
		cidr_blocks = ["106.73.165.192/32"]
	}
	#アウトバウンドルール
	#デフォルトの設定
	egress {
		from_port   = 0
		to_port     = 0
		protocol    = "-1"
		cidr_blocks = ["0.0.0.0/0"]
	}

	tags = { Name = "aws_HUMIDAI_SG" }
}

#踏み台のEC2を作成
resource "aws_instance" "Terra_HUMIDAI" {
	ami                    = data.aws_ami.Terra_AMI.id
 	instance_type          = "t3.micro"
  	subnet_id              = aws_subnet.Terra_Pub_Subnet.id
  	key_name               = "AWS_AND_TERRA_BATION_SSHKEY"
  	#公開IPを付与
	#この設定でEIPと関連付けが可能
  	associate_public_ip_address = true
	#セキュリティグループを指定。マスト  
	security_groups = [aws_security_group.Terra_HUMIDAI_SG.id]

	#使用するセキュリティグループを先に作成する指示
	depends_on = [aws_security_group.Terra_HUMIDAI_SG]

  	tags = { Name = "aws_HUMIDAI" }
}

#DHCPを作成
resource "aws_vpc_dhcp_options" "Terra_DHCP" {
	domain_name_servers = ["8.8.8.8", "8.8.4.4"]
}

#DHCPを該当VPCにアタッチ
resource "aws_vpc_dhcp_options_association" "DHCP_attatch" {
	vpc_id          = aws_vpc.Terra_VPC.id
	dhcp_options_id = aws_vpc_dhcp_options.Terra_DHCP.id
}

#NAT用EIP作成
resource "aws_eip" "Terra_NAT_EIP" {
	#このEIPをVPC向けに割り当てる
 	domain = "vpc"
  	tags = {
    Name = "aws_NAT_EIP"
	}
}

#NAT作成
#パブリックサブネット（1a）に作成
resource "aws_nat_gateway" "Terra_NATGW" {
	#上で作成したEIPをこのNATに割り当てる
  	allocation_id = aws_eip.Terra_NAT_EIP.id
	#NATを配置するサブネットを指定。ここでは1aに配置したパブリックサブネット
  	subnet_id     = aws_subnet.Terra_Pub_Subnet.id
  	#先にIGWを作成する指示
  	depends_on    = [aws_internet_gateway.Terra_IGW]

  	tags = {
    	Name = "aws_NATGW_1a"
  	}
}

#既存のTerra_Pri_RouteTableにNATルート追加
resource "aws_route" "Terra_Pri_to_NAT" {
	#使用するルートテーブルを指定
	#インターネット用のIPアドレスを指定
	#上記の宛先で使用するNATゲートウェイを指定
	#先にNATゲートウェイを作成する指示
	route_table_id         = aws_route_table.Terra_Pri_RouteTable.id
	destination_cidr_block = "0.0.0.0/0"
	nat_gateway_id         = aws_nat_gateway.Terra_NATGW.id
	depends_on             = [aws_nat_gateway.Terra_NATGW]
}

#Route53のホストゾーン（DNS管理ゾーン）を作成
resource  "aws_route53_zone" "main" {
	#取得したいホストゾーンのドメインを指定
  	name = "cheapster.tokyo"
}

#Aレコードの作成
#AコードでALBにアタッチ
resource "aws_route53_record" "www" {
	#使用したいホストゾーンのIDを指定
  	zone_id = aws_route53_zone.main.zone_id
  	#www.example.comの場合、"www"を指定
  	name    = "www"
	#Aレコード＝TPv4アドレス向け          
  	type    = "A"

  	alias {
		#紐づけるALBのDNS名
    	name                   = aws_lb.Terra_ALB.dns_name
		#紐づけるALBのホストゾーンID
    	zone_id                = aws_lb.Terra_ALB.zone_id
		#ALBのターゲットの安全
    	evaluate_target_health = true
  	}
	#先にALBを作成する指示
	depends_on = [aws_lb.Terra_ALB]
}