<#
    .SYNOPSIS
        Defines the core Microsoft.DSC authoring types.
#>
if (-not ('Microsoft.DSC.Configuration' -as [System.Type]))
{
    $microsoftDscAuthoringTypes = @'
using System;
using System.Collections;
using System.Collections.Generic;
using System.Reflection;

namespace Microsoft.DSC
{
    public sealed class Expression
    {
        public string Value { get; set; }

        public Expression()
        {
        }

        public Expression(string value)
        {
            this.Value = value;
        }

        public override string ToString()
        {
            return this.Value;
        }

        public static implicit operator string(Expression expression)
        {
            return expression == null ? null : expression.Value;
        }
    }

    public sealed class Directives
    {
        public string SecurityContext { get; set; }

        public Hashtable ToHashtable()
        {
            Hashtable result = new Hashtable(StringComparer.OrdinalIgnoreCase);

            if (!String.IsNullOrEmpty(this.SecurityContext))
            {
                result["securityContext"] = this.SecurityContext;
            }

            return result;
        }
    }

    public sealed class ResourceDirectives
    {
        public string RequireAdapter { get; set; }

        public Hashtable ToHashtable()
        {
            Hashtable result = new Hashtable(StringComparer.OrdinalIgnoreCase);

            if (!String.IsNullOrEmpty(this.RequireAdapter))
            {
                result["requireAdapter"] = this.RequireAdapter;
            }

            return result;
        }
    }

    public sealed class Resource
    {
        public string Name { get; set; }
        public string Type { get; set; }
        public object Properties { get; set; }
        public string[] DependsOn { get; set; }
        public ResourceDirectives Directives { get; set; }
        public Hashtable Metadata { get; set; }

        public Resource()
        {
            this.Metadata = new Hashtable(StringComparer.OrdinalIgnoreCase);
        }

        public Hashtable ToHashtable()
        {
            Hashtable result = new Hashtable(StringComparer.OrdinalIgnoreCase);

            if (!String.IsNullOrEmpty(this.Name))
            {
                result["name"] = this.Name;
            }

            if (!String.IsNullOrEmpty(this.Type))
            {
                result["type"] = this.Type;
            }

            if (this.Properties != null)
            {
                result["properties"] = AuthoringData.Normalize(this.Properties);
            }

            if (this.DependsOn != null && this.DependsOn.Length > 0)
            {
                result["dependsOn"] = this.DependsOn;
            }

            if (this.Directives != null)
            {
                Hashtable directives = this.Directives.ToHashtable();

                if (directives.Count > 0)
                {
                    result["directives"] = directives;
                }
            }

            if (this.Metadata != null && this.Metadata.Count > 0)
            {
                result["metadata"] = AuthoringData.Normalize(this.Metadata);
            }

            return result;
        }
    }

    public sealed class Configuration
    {
        public string Schema { get; set; }
        public object Parameters { get; set; }
        public Directives Directives { get; set; }
        public List<Resource> Resources { get; set; }
        public Hashtable Metadata { get; set; }

        public Configuration()
        {
            this.Schema = "https://aka.ms/dsc/schemas/v3/bundled/config/document.json";
            this.Resources = new List<Resource>();
            this.Metadata = new Hashtable(StringComparer.OrdinalIgnoreCase);
        }

        public Hashtable ToHashtable()
        {
            Hashtable result = new Hashtable(StringComparer.OrdinalIgnoreCase);

            if (!String.IsNullOrEmpty(this.Schema))
            {
                result["$schema"] = this.Schema;
            }

            if (this.Parameters != null)
            {
                result["parameters"] = AuthoringData.Normalize(this.Parameters);
            }

            if (this.Directives != null)
            {
                Hashtable directives = this.Directives.ToHashtable();

                if (directives.Count > 0)
                {
                    result["directives"] = directives;
                }
            }

            if (this.Resources != null && this.Resources.Count > 0)
            {
                ArrayList resources = new ArrayList();

                foreach (Resource resource in this.Resources)
                {
                    resources.Add(resource.ToHashtable());
                }

                result["resources"] = resources;
            }

            if (this.Metadata != null && this.Metadata.Count > 0)
            {
                result["metadata"] = AuthoringData.Normalize(this.Metadata);
            }

            return result;
        }
    }

    internal static class AuthoringData
    {
        internal static object Normalize(object value)
        {
            if (value == null)
            {
                return null;
            }

            if (value is string)
            {
                return value;
            }

            Expression expression = value as Expression;

            if (expression != null)
            {
                return expression.Value;
            }

            MethodInfo toHashtable = value.GetType().GetMethod("ToHashtable", Type.EmptyTypes);

            if (toHashtable != null && toHashtable.DeclaringType != typeof(Hashtable))
            {
                return toHashtable.Invoke(value, null);
            }

            IDictionary dictionary = value as IDictionary;

            if (dictionary != null)
            {
                Hashtable result = new Hashtable(StringComparer.OrdinalIgnoreCase);

                foreach (DictionaryEntry entry in dictionary)
                {
                    result[entry.Key] = Normalize(entry.Value);
                }

                return result;
            }

            IEnumerable enumerable = value as IEnumerable;

            if (enumerable != null)
            {
                ArrayList result = new ArrayList();

                foreach (object item in enumerable)
                {
                    result.Add(Normalize(item));
                }

                return result;
            }

            Type valueType = value.GetType();

            if (valueType.IsPrimitive || value is decimal || value is DateTime || value is Guid)
            {
                return value;
            }

            Hashtable properties = new Hashtable(StringComparer.OrdinalIgnoreCase);

            foreach (PropertyInfo property in valueType.GetProperties(BindingFlags.Instance | BindingFlags.Public))
            {
                if (!property.CanRead || property.GetIndexParameters().Length > 0)
                {
                    continue;
                }

                object propertyValue = property.GetValue(value, null);

                if (propertyValue != null)
                {
                    properties[property.Name] = Normalize(propertyValue);
                }
            }

            return properties;
        }
    }
}
'@

    Add-Type -TypeDefinition $microsoftDscAuthoringTypes -Language CSharp
}