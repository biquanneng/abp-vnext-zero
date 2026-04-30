#!/bin/bash
m=$1
cd ./src/AbpZero.EntityFrameworkCore
echo "Migration Message: $m"
dotnet ef migrations add $m -s ../AbpZero.HttpApi.Host
cd ../../
