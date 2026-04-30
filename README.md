# AbpVNextZero

## 介绍

基于AbpVNext构建轻量的模块框架，移除官网架构中非必要的功能，并对CI&CD做了进一步的支持，支持docker镜像生成、k8s部署，它是针对的是微服务的快速启动模板。

## 使用

使用 `rename.ps1` 或 `rename.sh` 可以基于当前模板生成一个新的服务项目，并自动替换项目名、命名空间、解决方案名、项目文件名和相关配置中的模板占位符。

### macOS / Linux

进入模板根目录后执行：

```bash
./rename.sh YourProjectName
```

如果需要带公司名前缀：

```bash
./rename.sh YourProjectName YourCompanyName
```

### Windows PowerShell

进入模板根目录后执行：

```powershell
.\rename.ps1 YourProjectName
```

如果需要带公司名前缀：

```powershell
.\rename.ps1 YourProjectName YourCompanyName
```

### 参数规则

- `YourProjectName` 必填，必须以大写字母开头，只能包含字母和数字，例如 `OrderService`。
- `YourCompanyName` 可选，必须以大写字母开头，只能包含字母和数字，例如 `Acme`。
- 不传公司名时，会在当前目录生成 `YourProjectName` 文件夹。
- 传入公司名时，会在当前目录生成 `YourCompanyName.YourProjectName` 文件夹。

脚本会跳过 `.git`、`bin`、`obj`、`.DS_Store` 等目录或文件，并在生成结束后检查是否仍有 `AbpZero`、`AbpCompanyName` 占位符残留。

## CI&CD说明

CI和CD实现了在dev分支上有提交或者请求合并后，构建、推送到镜像本地镜像库中，然后部署到k8s集群。

实现步骤为
1. 使用宿主机的`dotnet`命令编译程序
2. docker构建并推送镜像
3. 拉取gitlab的配置的文件环境变量生成k8s集群连接配置
4. 使用`envsubst`或流水线变量替换`manifests/overlays/test`、`manifests/overlays/prod`中的环境变量
5. 使用`kubectl apply -k`应用对应环境的kustomize清单
